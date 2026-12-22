package org.mixxx;

import android.app.DownloadManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.PackageInstaller;
import android.database.Cursor;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import android.util.Log;

import androidx.core.content.FileProvider;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.io.RandomAccessFile;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentLinkedQueue;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicLong;

/// Network and installer side of the in-app update (QmlAppUpdateProxy). The
/// TLS backend of Qt has no OpenSSL in the APK, so the requests are made by
/// Android. The APK is downloaded by the DownloadManager, which shows its
/// progress in a notification and goes on while Mixxx is in the background.
public class AppUpdater {
    private static final String TAG = "MixxxAppUpdater";
    private static final String APK_MIME_TYPE = "application/vnd.android.package-archive";
    private static final String UPDATES_DIR = "updates";
    private static final int CONNECT_TIMEOUT_MILLIS = 10000;
    private static final int READ_TIMEOUT_MILLIS = 25000;
    private static final int PARALLEL_THREADS = 6;
    private static final int CHUNK_BUFFER_SIZE = 65536;
    private static final int LAN_BUFFER_SIZE = 262144;
    private static final int MAX_REDIRECTS = 8;
    private static final int MAX_CHUNK_RETRIES = 6;
    private static final long CHUNK_SIZE_BYTES = 8L * 1024L * 1024L;
    private static final long MIN_PARALLEL_BYTES = 1024L * 1024L;
    private static final long PARALLEL_ID_BASE = 1_000_000_000L;
    private static final String LAN_BASE_URL = "http://192.168.1.46:8765/";
    private static final int LAN_PROBE_TIMEOUT_MILLIS = 1200;

    private static final AtomicLong sNextParallelId = new AtomicLong(PARALLEL_ID_BASE);
    private static final Map<Long, ParallelDownloadTask> sParallelTasks =
            new ConcurrentHashMap<>();

    private static final class ParallelDownloadTask {
        final long id;
        final String url;
        final String fileName;
        final String title;
        final File targetFile;
        final File partFile;
        final AtomicBoolean cancelled = new AtomicBoolean(false);
        final AtomicLong downloadedBytes = new AtomicLong(0);
        volatile long totalBytes = 0;
        volatile int status = DownloadManager.STATUS_RUNNING;
        volatile long fallbackDownloadId = -1;
        volatile ExecutorService pool;

        ParallelDownloadTask(long id, String url, String fileName, String title, File targetFile) {
            this.id = id;
            this.url = url;
            this.fileName = fileName;
            this.title = title;
            this.targetFile = targetFile;
            this.partFile = new File(targetFile.getParentFile(), fileName + ".part");
        }
    }

    public static final int INSTALL_STARTED = 0;
    public static final int INSTALL_NEEDS_PERMISSION = 1;
    public static final int INSTALL_FAILED = 2;

    /// The body of a GET request, or null if it failed. Blocking: not to be
    /// called on the main thread of Android.
    public static String fetch(String url, String userAgent) {
        HttpURLConnection connection = null;
        try {
            connection = (HttpURLConnection) new URL(url).openConnection();
            connection.setConnectTimeout(CONNECT_TIMEOUT_MILLIS);
            connection.setReadTimeout(READ_TIMEOUT_MILLIS);
            connection.setRequestProperty("Accept", "application/vnd.github+json");
            connection.setRequestProperty("User-Agent", userAgent);
            final int responseCode = connection.getResponseCode();
            if (responseCode != HttpURLConnection.HTTP_OK) {
                Log.w(TAG, "GET " + url + " returned " + responseCode);
                return null;
            }
            try (InputStream input = connection.getInputStream()) {
                ByteArrayOutputStream output = new ByteArrayOutputStream();
                byte[] buffer = new byte[16384];
                int length;
                while ((length = input.read(buffer)) != -1) {
                    output.write(buffer, 0, length);
                }
                return new String(output.toByteArray(), StandardCharsets.UTF_8);
            }
        } catch (IOException | ClassCastException e) {
            Log.w(TAG, "GET " + url + " failed", e);
            return null;
        } finally {
            if (connection != null) {
                connection.disconnect();
            }
        }
    }

    /// The folder of the downloaded APKs (in the app's external files)
    public static String updatesDir(Context context) {
        File dir = new File(context.getExternalFilesDir(null), UPDATES_DIR);
        dir.mkdirs();
        return dir.getAbsolutePath();
    }

    /// Resolves HTTP redirects (e.g. GitHub Releases -> objects.githubusercontent.com)
    /// and returns a final URL ready for Range requests.
    private static String resolveFinalUrl(String url) throws IOException {
        String current = url;
        for (int i = 0; i < MAX_REDIRECTS; i++) {
            HttpURLConnection conn = null;
            try {
                conn = (HttpURLConnection) new URL(current).openConnection();
                conn.setInstanceFollowRedirects(false);
                conn.setConnectTimeout(CONNECT_TIMEOUT_MILLIS);
                conn.setReadTimeout(READ_TIMEOUT_MILLIS);
                conn.setRequestProperty("User-Agent", "Mixxx-Android-Updater");
                conn.setRequestProperty("Range", "bytes=0-0");
                int code = conn.getResponseCode();
                if (code == HttpURLConnection.HTTP_MOVED_PERM
                        || code == HttpURLConnection.HTTP_MOVED_TEMP
                        || code == HttpURLConnection.HTTP_SEE_OTHER
                        || code == 307
                        || code == 308) {
                    String loc = conn.getHeaderField("Location");
                    if (loc == null || loc.isEmpty()) {
                        return current;
                    }
                    current = new URL(new URL(current), loc).toString();
                    continue;
                }
                return current;
            } finally {
                if (conn != null) {
                    conn.disconnect();
                }
            }
        }
        return current;
    }

    /// Probes whether the resolved URL supports HTTP Range requests and returns
    /// total content length in bytes, or -1 if Range is unsupported.
    private static long probeRangeSupport(String resolvedUrl) {
        HttpURLConnection conn = null;
        try {
            conn = (HttpURLConnection) new URL(resolvedUrl).openConnection();
            conn.setInstanceFollowRedirects(true);
            conn.setConnectTimeout(CONNECT_TIMEOUT_MILLIS);
            conn.setReadTimeout(READ_TIMEOUT_MILLIS);
            conn.setRequestProperty("User-Agent", "Mixxx-Android-Updater");
            conn.setRequestProperty("Range", "bytes=0-0");
            int code = conn.getResponseCode();
            if (code == HttpURLConnection.HTTP_PARTIAL) {
                String contentRange = conn.getHeaderField("Content-Range");
                if (contentRange != null) {
                    int slash = contentRange.lastIndexOf('/');
                    if (slash >= 0 && slash + 1 < contentRange.length()) {
                        String totalStr = contentRange.substring(slash + 1).trim();
                        if (!"*".equals(totalStr)) {
                            return Long.parseLong(totalStr);
                        }
                    }
                }
            }
        } catch (Throwable e) {
            Log.w(TAG, "Range probe failed for " + resolvedUrl, e);
        } finally {
            if (conn != null) {
                conn.disconnect();
            }
        }
        return -1;
    }

    private static long startDownloadManagerFallback(
            Context context, String url, String fileName, String title) {
        DownloadManager manager =
                (DownloadManager) context.getSystemService(Context.DOWNLOAD_SERVICE);
        if (manager == null) {
            return -1;
        }
        // The DownloadManager doesn't overwrite, it would add a suffix
        new File(updatesDir(context), fileName).delete();
        try {
            DownloadManager.Request request = new DownloadManager.Request(Uri.parse(url));
            request.setTitle(title);
            request.setMimeType(APK_MIME_TYPE);
            try {
                request.setNotificationVisibility(DownloadManager.Request.VISIBILITY_HIDDEN);
            } catch (SecurityException ignored) {
                request.setNotificationVisibility(
                        DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED);
            }
            request.setDestinationInExternalFilesDir(context, null, UPDATES_DIR + "/" + fileName);
            return manager.enqueue(request);
        } catch (IllegalArgumentException | IllegalStateException | SecurityException e) {
            Log.w(TAG, "Unable to start downloading " + url, e);
            return -1;
        }
    }

    private static void downloadChunkWithRetry(
            ParallelDownloadTask task, String resolvedUrl, long start, long end, int chunkIndex)
            throws IOException {
        long written = 0;
        IOException lastError = null;
        for (int attempt = 1; attempt <= MAX_CHUNK_RETRIES; attempt++) {
            if (task.cancelled.get()) {
                throw new IOException("Cancelled");
            }
            HttpURLConnection conn = null;
            try {
                long reqStart = start + written;
                if (reqStart > end) {
                    return;
                }
                conn = (HttpURLConnection) new URL(resolvedUrl).openConnection();
                conn.setInstanceFollowRedirects(true);
                conn.setConnectTimeout(CONNECT_TIMEOUT_MILLIS);
                conn.setReadTimeout(READ_TIMEOUT_MILLIS);
                conn.setRequestProperty("User-Agent", "Mixxx-Android-Updater");
                conn.setRequestProperty("Range", "bytes=" + reqStart + "-" + end);
                int code = conn.getResponseCode();
                if (code != HttpURLConnection.HTTP_PARTIAL) {
                    throw new IOException("Chunk " + chunkIndex + " HTTP " + code);
                }
                try (InputStream in = conn.getInputStream();
                     RandomAccessFile raf = new RandomAccessFile(task.partFile, "rw")) {
                    raf.seek(reqStart);
                    byte[] buffer = new byte[CHUNK_BUFFER_SIZE];
                    int read;
                    while ((read = in.read(buffer)) != -1) {
                        if (task.cancelled.get()) {
                            throw new IOException("Cancelled");
                        }
                        raf.write(buffer, 0, read);
                        written += read;
                        task.downloadedBytes.addAndGet(read);
                    }
                }
                if (start + written > end) {
                    return;
                }
                lastError = new IOException("Chunk " + chunkIndex + " ended early");
            } catch (IOException e) {
                lastError = e;
                Log.w(TAG, "Chunk " + chunkIndex + " attempt " + attempt + " failed: " + e.getMessage());
                if (task.cancelled.get()) {
                    throw e;
                }
                try {
                    long backoffMs = Math.min(8000L, 400L * (1L << Math.min(attempt - 1, 4)));
                    Thread.sleep(backoffMs);
                } catch (InterruptedException ie) {
                    Thread.currentThread().interrupt();
                    throw new IOException("Interrupted", ie);
                }
            } finally {
                if (conn != null) {
                    conn.disconnect();
                }
            }
        }
        throw lastError != null ? lastError : new IOException("Chunk " + chunkIndex + " failed");
    }

    /// Probes http://192.168.1.46:8765/<fileName> with a 1.2s timeout.
    /// If the local LAN server responds 200 OK with > 1 MB, downloads directly over LAN
    /// and returns true. Otherwise returns false immediately so GitHub queue runs.
    private static boolean tryLanDownload(ParallelDownloadTask task) {
        final String lanUrl = LAN_BASE_URL + task.fileName;
        HttpURLConnection head = null;
        long totalBytes = -1;
        try {
            head = (HttpURLConnection) new URL(lanUrl).openConnection();
            head.setRequestMethod("HEAD");
            head.setConnectTimeout(LAN_PROBE_TIMEOUT_MILLIS);
            head.setReadTimeout(LAN_PROBE_TIMEOUT_MILLIS);
            head.setRequestProperty("User-Agent", "Mixxx-Android-Updater");
            int code = head.getResponseCode();
            if (code == HttpURLConnection.HTTP_OK) {
                totalBytes = head.getContentLengthLong();
            }
        } catch (IOException e) {
            return false;
        } finally {
            if (head != null) {
                head.disconnect();
            }
        }
        if (totalBytes < MIN_PARALLEL_BYTES || task.cancelled.get()) {
            return false;
        }

        Log.i(TAG, "LAN fast-path available (" + totalBytes + " bytes): " + lanUrl);
        long startMs = System.currentTimeMillis();
        task.totalBytes = totalBytes;
        task.downloadedBytes.set(0);
        task.partFile.delete();
        HttpURLConnection conn = null;
        try {
            conn = (HttpURLConnection) new URL(lanUrl).openConnection();
            conn.setConnectTimeout(LAN_PROBE_TIMEOUT_MILLIS);
            conn.setReadTimeout(READ_TIMEOUT_MILLIS);
            conn.setRequestProperty("User-Agent", "Mixxx-Android-Updater");
            if (conn.getResponseCode() != HttpURLConnection.HTTP_OK) {
                return false;
            }
            try (InputStream in = conn.getInputStream();
                 RandomAccessFile raf = new RandomAccessFile(task.partFile, "rw")) {
                raf.setLength(totalBytes);
                byte[] buffer = new byte[LAN_BUFFER_SIZE];
                int read;
                long written = 0;
                while ((read = in.read(buffer)) != -1) {
                    if (task.cancelled.get()) {
                        return false;
                    }
                    raf.write(buffer, 0, read);
                    written += read;
                    task.downloadedBytes.set(written);
                }
                if (written < totalBytes) {
                    Log.w(TAG, "LAN fast-path incomplete (" + written + "/" + totalBytes + "), switching to GitHub");
                    task.partFile.delete();
                    task.downloadedBytes.set(0);
                    return false;
                }
            }
            if (task.targetFile.exists()) {
                task.targetFile.delete();
            }
            if (!task.partFile.renameTo(task.targetFile)) {
                return false;
            }
            double secs = Math.max(0.1, (System.currentTimeMillis() - startMs) / 1000.0);
            double mbps = (totalBytes / (1024.0 * 1024.0)) / secs;
            Log.i(TAG, String.format("LAN fast-path completed in %.1fs (%.2f MB/s): %s",
                    secs, mbps, task.targetFile.getAbsolutePath()));
            task.status = DownloadManager.STATUS_SUCCESSFUL;
            return true;
        } catch (IOException e) {
            Log.w(TAG, "LAN fast-path failed, switching to GitHub 8MB queue: " + e.getMessage());
            task.partFile.delete();
            task.downloadedBytes.set(0);
            return false;
        } finally {
            if (conn != null) {
                conn.disconnect();
            }
        }
    }

    /// Starts downloading url to fileName in updatesDir() using LAN fast-path first,
    /// then a dynamic 8 MB chunk queue (6 threads, 6 retries with exponential backoff)
    /// for GitHub, falling back to DownloadManager only if HTTP Range is unsupported.
    public static long startDownload(Context context, String url, String fileName, String title) {
        final Context appContext = context.getApplicationContext();
        final File targetFile = new File(updatesDir(appContext), fileName);
        targetFile.delete();

        final long taskId = sNextParallelId.getAndIncrement();
        final ParallelDownloadTask task =
                new ParallelDownloadTask(taskId, url, fileName, title, targetFile);
        sParallelTasks.put(taskId, task);

        new Thread(() -> {
            ExecutorService pool = null;
            try {
                if (tryLanDownload(task)) {
                    return;
                }
                if (task.cancelled.get()) {
                    task.status = DownloadManager.STATUS_FAILED;
                    return;
                }

                String resolvedUrl = resolveFinalUrl(url);
                long totalBytes = probeRangeSupport(resolvedUrl);
                if (task.cancelled.get()) {
                    task.status = DownloadManager.STATUS_FAILED;
                    return;
                }
                if (totalBytes < MIN_PARALLEL_BYTES) {
                    Log.i(TAG, "Range unsupported or small file (" + totalBytes + "), falling back to DownloadManager");
                    long dmId = startDownloadManagerFallback(appContext, url, fileName, title);
                    task.fallbackDownloadId = dmId;
                    if (dmId < 0) {
                        task.status = DownloadManager.STATUS_FAILED;
                    }
                    return;
                }

                long startMs = System.currentTimeMillis();
                task.totalBytes = totalBytes;
                task.downloadedBytes.set(0);
                task.partFile.delete();
                try (RandomAccessFile raf = new RandomAccessFile(task.partFile, "rw")) {
                    raf.setLength(totalBytes);
                }

                final ConcurrentLinkedQueue<long[]> queue = new ConcurrentLinkedQueue<>();
                int chunkIdx = 0;
                for (long start = 0; start < totalBytes; start += CHUNK_SIZE_BYTES) {
                    long end = Math.min(totalBytes - 1, start + CHUNK_SIZE_BYTES - 1);
                    queue.add(new long[] {start, end, chunkIdx++});
                }

                Log.i(TAG, "GitHub 8MB queue starting (" + PARALLEL_THREADS + " threads, "
                        + chunkIdx + " chunks, " + totalBytes + " bytes): " + fileName);
                pool = Executors.newFixedThreadPool(PARALLEL_THREADS);
                task.pool = pool;
                List<Future<?>> futures = new ArrayList<>(PARALLEL_THREADS);
                for (int i = 0; i < PARALLEL_THREADS; i++) {
                    futures.add(pool.submit(() -> {
                        long[] job;
                        while ((job = queue.poll()) != null) {
                            if (task.cancelled.get()) {
                                throw new IOException("Cancelled");
                            }
                            downloadChunkWithRetry(task, resolvedUrl, job[0], job[1], (int) job[2]);
                        }
                        return null;
                    }));
                }
                for (Future<?> f : futures) {
                    f.get();
                }
                if (task.cancelled.get()) {
                    task.partFile.delete();
                    task.status = DownloadManager.STATUS_FAILED;
                    return;
                }
                if (task.targetFile.exists()) {
                    task.targetFile.delete();
                }
                if (!task.partFile.renameTo(task.targetFile)) {
                    throw new IOException("Failed to rename " + task.partFile + " to " + task.targetFile);
                }
                double secs = Math.max(0.1, (System.currentTimeMillis() - startMs) / 1000.0);
                double mbps = (totalBytes / (1024.0 * 1024.0)) / secs;
                Log.i(TAG, String.format("GitHub 8MB queue completed in %.1fs (%.2f MB/s): %s",
                        secs, mbps, task.targetFile.getAbsolutePath()));
                task.status = DownloadManager.STATUS_SUCCESSFUL;
            } catch (Throwable e) {
                task.partFile.delete();
                if (task.cancelled.get()) {
                    task.status = DownloadManager.STATUS_FAILED;
                    return;
                }
                Log.w(TAG, "GitHub 8MB queue failed, falling back to DownloadManager", e);
                long dmId = startDownloadManagerFallback(appContext, url, fileName, title);
                task.fallbackDownloadId = dmId;
                if (dmId < 0) {
                    task.status = DownloadManager.STATUS_FAILED;
                }
            } finally {
                if (pool != null) {
                    pool.shutdownNow();
                }
                task.pool = null;
            }
        }, "MixxxParallelUpdater").start();

        return taskId;
    }

    /// {status, bytes downloaded, total bytes} of a download: status is one
    /// of DownloadManager.STATUS_*, or -1 if the download is unknown
    public static long[] queryDownload(Context context, long id) {
        ParallelDownloadTask task = sParallelTasks.get(id);
        if (task != null) {
            long dmId = task.fallbackDownloadId;
            if (dmId >= 0) {
                return queryDownloadManager(context, dmId);
            }
            return new long[] {task.status, task.downloadedBytes.get(), task.totalBytes};
        }
        return queryDownloadManager(context, id);
    }

    private static long[] queryDownloadManager(Context context, long id) {
        long[] result = {-1, 0, 0};
        DownloadManager manager =
                (DownloadManager) context.getSystemService(Context.DOWNLOAD_SERVICE);
        if (manager == null) {
            return result;
        }
        try (Cursor cursor = manager.query(new DownloadManager.Query().setFilterById(id))) {
            if (cursor != null && cursor.moveToFirst()) {
                result[0] = cursor.getInt(
                        cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS));
                result[1] = cursor.getLong(cursor.getColumnIndexOrThrow(
                        DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR));
                result[2] = cursor.getLong(
                        cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_TOTAL_SIZE_BYTES));
            }
        } catch (IllegalArgumentException e) {
            Log.w(TAG, "Unable to query download " + id, e);
        }
        return result;
    }

    public static void cancelDownload(Context context, long id) {
        ParallelDownloadTask task = sParallelTasks.remove(id);
        if (task != null) {
            task.cancelled.set(true);
            ExecutorService pool = task.pool;
            if (pool != null) {
                pool.shutdownNow();
            }
            task.partFile.delete();
            long dmId = task.fallbackDownloadId;
            if (dmId >= 0) {
                cancelDownloadManager(context, dmId);
            }
            return;
        }
        cancelDownloadManager(context, id);
    }

    private static void cancelDownloadManager(Context context, long id) {
        DownloadManager manager =
                (DownloadManager) context.getSystemService(Context.DOWNLOAD_SERVICE);
        if (manager != null) {
            manager.remove(id);
        }
    }

    private static void launchActionViewInstaller(Context context, File apkFile) {
        try {
            Uri uri = FileProvider.getUriForFile(
                    context, context.getPackageName() + ".updateprovider", apkFile);
            Intent intent = new Intent(Intent.ACTION_VIEW);
            intent.setDataAndType(uri, APK_MIME_TYPE);
            intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
            if (intent.resolveActivity(context.getPackageManager()) == null) {
                intent = new Intent(Intent.ACTION_INSTALL_PACKAGE);
                intent.setDataAndType(uri, APK_MIME_TYPE);
                intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
                intent.putExtra(Intent.EXTRA_NOT_UNKNOWN_SOURCE, true);
            }
            context.startActivity(intent);
        } catch (Throwable e) {
            Log.w(TAG, "Fallback ACTION_VIEW installer failed for " + apkFile.getAbsolutePath(), e);
        }
    }

    /// Streams the APK into Android PackageInstaller.Session so the system
    /// stages the full 317 MB package before replacing Mixxx (avoids HyperOS/MIUI
    /// FileProvider deadlock), with ACTION_VIEW fallback.
    public static int install(Context context, String path) {
        try {
            final Context appContext = context.getApplicationContext();
            final File apkFile = new File(path);
            if (!apkFile.exists() || apkFile.length() <= 0) {
                Log.w(TAG, "APK missing for install: " + path);
                return INSTALL_FAILED;
            }
            if (!appContext.getPackageManager().canRequestPackageInstalls()) {
                Intent settings = new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:" + appContext.getPackageName()));
                settings.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                appContext.startActivity(settings);
                return INSTALL_NEEDS_PERMISSION;
            }

            new Thread(() -> {
                PackageInstaller.Session session = null;
                try {
                    final String action = appContext.getPackageName() + ".ACTION_INSTALL_COMMIT";
                    BroadcastReceiver receiver = new BroadcastReceiver() {
                        @Override
                        public void onReceive(Context ctx, Intent intent) {
                            int status = intent.getIntExtra(
                                    PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE);
                            if (status == PackageInstaller.STATUS_PENDING_USER_ACTION) {
                                Intent confirmIntent = intent.getParcelableExtra(Intent.EXTRA_INTENT);
                                if (confirmIntent != null) {
                                    confirmIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                                    try {
                                        appContext.startActivity(confirmIntent);
                                    } catch (Throwable t) {
                                        Log.w(TAG, "Failed to start confirmIntent", t);
                                    }
                                }
                                return;
                            }
                            try {
                                appContext.unregisterReceiver(this);
                            } catch (Throwable ignored) {
                            }
                            if (status != PackageInstaller.STATUS_SUCCESS
                                    && status != PackageInstaller.STATUS_FAILURE_ABORTED) {
                                String msg = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE);
                                Log.w(TAG, "PackageInstaller failed status=" + status + " msg=" + msg);
                                launchActionViewInstaller(appContext, apkFile);
                            }
                        }
                    };
                    IntentFilter filter = new IntentFilter(action);
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        appContext.registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED);
                    } else {
                        appContext.registerReceiver(receiver, filter);
                    }

                    PackageInstaller installer = appContext.getPackageManager().getPackageInstaller();
                    PackageInstaller.SessionParams params = new PackageInstaller.SessionParams(
                            PackageInstaller.SessionParams.MODE_FULL_INSTALL);
                    params.setAppPackageName(appContext.getPackageName());
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        params.setRequireUserAction(
                                PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED);
                    }
                    int sessionId = installer.createSession(params);
                    session = installer.openSession(sessionId);
                    try (InputStream in = new FileInputStream(apkFile);
                         OutputStream out = session.openWrite("base.apk", 0, apkFile.length())) {
                        byte[] buffer = new byte[65536];
                        int read;
                        while ((read = in.read(buffer)) != -1) {
                            out.write(buffer, 0, read);
                        }
                        session.fsync(out);
                    }
                    int flags = PendingIntent.FLAG_UPDATE_CURRENT;
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        flags |= PendingIntent.FLAG_MUTABLE;
                    }
                    PendingIntent pendingIntent = PendingIntent.getBroadcast(
                            appContext, sessionId, new Intent(action), flags);
                    session.commit(pendingIntent.getIntentSender());
                    session.close();
                    session = null;
                } catch (Throwable e) {
                    Log.w(TAG, "PackageInstaller.Session failed, falling back to ACTION_VIEW", e);
                    if (session != null) {
                        try {
                            session.abandon();
                        } catch (Throwable ignored) {
                        }
                    }
                    launchActionViewInstaller(appContext, apkFile);
                }
            }, "MixxxApkInstaller").start();

            return INSTALL_STARTED;
        } catch (Throwable e) {
            Log.w(TAG, "Unable to open the installer for " + path, e);
            return INSTALL_FAILED;
        }
    }

    public static boolean shareProfileFile(Context context, String filePath, String profileName) {
        if (context == null || filePath == null || filePath.isEmpty()) {
            return false;
        }
        try {
            Context appContext = context.getApplicationContext();
            File src = new File(filePath);
            if (!src.exists()) {
                return false;
            }
            File cacheCopy = new File(appContext.getCacheDir(), src.getName());
            try (InputStream in = new FileInputStream(src);
                 OutputStream out = new java.io.FileOutputStream(cacheCopy)) {
                byte[] buffer = new byte[16384];
                int read;
                while ((read = in.read(buffer)) != -1) {
                    out.write(buffer, 0, read);
                }
            }
            Uri uri = FileProvider.getUriForFile(
                    appContext, appContext.getPackageName() + ".updateprovider", cacheCopy);
            Intent sendIntent = new Intent(Intent.ACTION_SEND);
            sendIntent.setType("application/json");
            sendIntent.putExtra(Intent.EXTRA_STREAM, uri);
            sendIntent.putExtra(Intent.EXTRA_SUBJECT, "Mixxx MIDI: " + profileName);
            sendIntent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            Intent chooser = Intent.createChooser(sendIntent, "Compartir perfil MIDI");
            chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            appContext.startActivity(chooser);
            return true;
        } catch (Throwable e) {
            Log.w(TAG, "Unable to share MIDI profile " + filePath, e);
            return false;
        }
    }
}
