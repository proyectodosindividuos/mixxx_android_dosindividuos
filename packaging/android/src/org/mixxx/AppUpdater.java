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
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;

/// Network and installer side of the in-app update (QmlAppUpdateProxy). The
/// TLS backend of Qt has no OpenSSL in the APK, so the requests are made by
/// Android. The APK is downloaded by the DownloadManager, which shows its
/// progress in a notification and goes on while Mixxx is in the background.
public class AppUpdater {
    private static final String TAG = "MixxxAppUpdater";
    private static final String APK_MIME_TYPE = "application/vnd.android.package-archive";
    private static final String UPDATES_DIR = "updates";
    private static final int CONNECT_TIMEOUT_MILLIS = 10000;
    private static final int READ_TIMEOUT_MILLIS = 15000;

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

    /// Starts downloading url to fileName in updatesDir(). Returns the id of
    /// the download, or -1.
    public static long startDownload(Context context, String url, String fileName, String title) {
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

    /// {status, bytes downloaded, total bytes} of a download: status is one
    /// of DownloadManager.STATUS_*, or -1 if the download is unknown
    public static long[] queryDownload(Context context, long id) {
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
