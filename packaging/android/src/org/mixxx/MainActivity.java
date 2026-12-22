package org.mixxx;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.database.Cursor;
import android.hardware.usb.UsbManager;
import android.net.Uri;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Matrix;
import android.media.ExifInterface;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.Process;
import android.provider.MediaStore;
import android.util.Log;
import android.view.WindowManager;
import androidx.core.content.ContextCompat;
import androidx.core.content.FileProvider;
import androidx.core.view.WindowCompat;
import androidx.core.view.WindowInsetsCompat;
import androidx.core.view.WindowInsetsControllerCompat;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import org.qtproject.qt.android.QtActivityBase;

public class MainActivity extends QtActivityBase {
    private static final String TAG = "MixxxMainActivity";
    private static final int REQ_SLIPMAT_GALLERY = 9101;
    private static final int REQ_SLIPMAT_CAMERA = 9102;
    private static volatile MainActivity sInstance = null;
    private static volatile String sPendingSlipmatPath = "";
    private static volatile File sCameraOutputFile = null;

    private final BroadcastReceiver mUsbHotplugReceiver = new BroadcastReceiver() {
        @Override
        public void onReceive(Context context, Intent intent) {
            if (UsbManager.ACTION_USB_DEVICE_DETACHED.equals(intent.getAction())) {
                try {
                    UsbPermission.onDeviceDetached(UsbPermission.getDeviceExtra(intent));
                } catch (RuntimeException e) {
                    Log.w(TAG, "Unable to read the detached USB device", e);
                }
            }
            UsbPermission.notifyDevicesChanged();
        }
    };

    private final Handler mUiHandler = new Handler(Looper.getMainLooper());

    @Override
    public void onResume() {
        super.onResume();
        UsbPermission.onActivityResumed(this);
        applyImmersiveCutoutMode();
        // Rescan already-attached USB/MIDI controllers after returning to foreground
        mUiHandler.postDelayed(UsbPermission::notifyDevicesChanged, 1200);
    }

    @Override
    public void onPause() {
        UsbPermission.onActivityPaused();
        super.onPause();
    }

    @Override
    public void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        sInstance = this;

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            getWindow().setPreferMinimalPostProcessing(true);
        }

        applyImmersiveCutoutMode();

        Process.setThreadPriority(Process.THREAD_PRIORITY_URGENT_DISPLAY);

        // USB_DEVICE_ATTACHED is only delivered to the activity through
        // onNewIntent, but USB_DEVICE_DETACHED needs a receiver. Both are
        // protected system broadcasts, which also reach receivers that other
        // apps can't send to.
        IntentFilter usbFilter = new IntentFilter();
        usbFilter.addAction(UsbManager.ACTION_USB_DEVICE_ATTACHED);
        usbFilter.addAction(UsbManager.ACTION_USB_DEVICE_DETACHED);
        // ContextCompat: the flags overload of Context.registerReceiver()
        // only exists from Android 13 (API 33), Mixxx runs from API 29.
        // Neither this nor the MIDI setup may keep Mixxx from opening:
        // without them only USB/MIDI hotplug is lost.
        try {
            ContextCompat.registerReceiver(
                    this, mUsbHotplugReceiver, usbFilter, ContextCompat.RECEIVER_NOT_EXPORTED);
        } catch (RuntimeException e) {
            Log.w(TAG, "Unable to register the USB hotplug receiver", e);
        }

        try {
            MidiHelper.init(this);
        } catch (RuntimeException e) {
            Log.w(TAG, "Unable to initialize MIDI", e);
        }

        // Why Mixxx ended last time, off the main thread
        final Context context = getApplicationContext();
        new Thread(() -> ExitReport.save(context), "MixxxExitReport").start();

        // Ensure already-connected USB/MIDI controllers are enumerated after ControllerManager initializes
        mUiHandler.postDelayed(UsbPermission::notifyDevicesChanged, 3000);
    }

    private void applyImmersiveCutoutMode() {
        WindowCompat.setDecorFitsSystemWindows(getWindow(), false);
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            WindowManager.LayoutParams lp = this.getWindow().getAttributes();
            lp.layoutInDisplayCutoutMode = Build.VERSION.SDK_INT >= Build.VERSION_CODES.R
                ? WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
                : WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES;
            this.getWindow().setAttributes(lp);
        }
        WindowInsetsControllerCompat windowInsetsController =
            WindowCompat.getInsetsController(getWindow(), getWindow().getDecorView());
        if (windowInsetsController != null) {
            windowInsetsController.setSystemBarsBehavior(
                WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
            windowInsetsController.hide(WindowInsetsCompat.Type.systemBars());
        }
    }

    @Override
    public void onWindowFocusChanged(boolean hasFocus) {
        super.onWindowFocusChanged(hasFocus);
        if (hasFocus) {
            applyImmersiveCutoutMode();
        }
    }

    /// Saves the settings and the loaded tracks on the main thread of Mixxx,
    /// waits for it at most a few seconds
    private static native void saveBeforeExit();

    @Override
    public void onDestroy() {
        try {
            unregisterReceiver(mUsbHotplugReceiver);
        } catch (IllegalArgumentException e) {
            // Receiver was not registered
        }
        if (isFinishing()) {
            // Qt ends the process with System.exit() while the threads of
            // Mixxx and Android are still running, which crashes in them at
            // times (e.g. in Android's hwui threads). Save what Mixxx has to
            // keep and end the process at once instead.
            try {
                saveBeforeExit();
            } catch (UnsatisfiedLinkError | RuntimeException e) {
                // The native library isn't loaded (yet), or saving failed:
                // the process still has to end, or the next open would
                // reuse it with a dead Qt activity
                Log.w(TAG, "Unable to save before exit", e);
            }
            Process.killProcess(Process.myPid());
        }
        super.onDestroy();
    }

    @Override
    protected void onNewIntent(android.content.Intent intent) {
        super.onNewIntent(intent);
        if (intent == null) {
            return;
        }
        setIntent(intent);
        if (UsbManager.ACTION_USB_DEVICE_ATTACHED.equals(intent.getAction())) {
            UsbPermission.notifyDevicesChanged();
        }
    }

    public static void pickSlipmatFromGallery() {
        final MainActivity act = sInstance;
        if (act == null) {
            return;
        }
        act.runOnUiThread(() -> {
            try {
                Intent getIntent = new Intent(Intent.ACTION_GET_CONTENT);
                getIntent.setType("image/*");
                getIntent.addCategory(Intent.CATEGORY_OPENABLE);
                Intent pickIntent = new Intent(Intent.ACTION_PICK, MediaStore.Images.Media.EXTERNAL_CONTENT_URI);
                pickIntent.setType("image/*");
                Intent chooser = Intent.createChooser(getIntent, "Seleccionar imagen de Slipmat");
                chooser.putExtra(Intent.EXTRA_INITIAL_INTENTS, new Intent[] { pickIntent });
                act.startActivityForResult(chooser, REQ_SLIPMAT_GALLERY);
            } catch (Exception e) {
                Log.w(TAG, "Unable to open gallery chooser", e);
            }
        });
    }

    public static void captureSlipmatFromCamera() {
        final MainActivity act = sInstance;
        if (act == null) {
            return;
        }
        act.runOnUiThread(() -> {
            try {
                Intent camIntent = new Intent(act, SlipmatCameraActivity.class);
                act.startActivityForResult(camIntent, REQ_SLIPMAT_CAMERA);
            } catch (Exception e) {
                Log.w(TAG, "Unable to open SlipmatCameraActivity, falling back", e);
                try {
                    File dir = new File(act.getFilesDir(), "slipmats");
                    if (!dir.exists()) {
                        dir.mkdirs();
                    }
                    File outFile = new File(dir, "slipmat_cam_" + System.currentTimeMillis() + ".jpg");
                    sCameraOutputFile = outFile;
                    Uri uri = FileProvider.getUriForFile(act, act.getPackageName() + ".updateprovider", outFile);
                    Intent extIntent = new Intent(MediaStore.ACTION_IMAGE_CAPTURE);
                    extIntent.putExtra(MediaStore.EXTRA_OUTPUT, uri);
                    extIntent.addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION | Intent.FLAG_GRANT_READ_URI_PERMISSION);
                    act.startActivityForResult(extIntent, REQ_SLIPMAT_CAMERA);
                } catch (Exception fallbackErr) {
                    Log.w(TAG, "Unable to open fallback camera", fallbackErr);
                }
            }
        });
    }

    private static Bitmap autoFrameCircle1x1(Bitmap src) {
        int w = src.getWidth();
        int h = src.getHeight();
        int minSide = Math.min(w, h);
        if (minSide < 32) return src;

        // Lightweight edge-based circle hint on 128x128 grayscale buffer (0 extra libs)
        final int S = 128;
        Bitmap small = Bitmap.createScaledBitmap(src, S, S, false);
        int[] px = new int[S * S];
        small.getPixels(px, 0, S, 0, 0, S, S);
        small.recycle();
        float[] gray = new float[S * S];
        for (int i = 0; i < px.length; i++) {
            int c = px[i];
            gray[i] = 0.299f * ((c >> 16) & 0xFF) + 0.587f * ((c >> 8) & 0xFF) + 0.114f * (c & 0xFF);
        }
        float[] grad = new float[S * S];
        for (int y = 1; y < S - 1; y++) {
            for (int x = 1; x < S - 1; x++) {
                float gx = gray[y * S + x + 1] - gray[y * S + x - 1];
                float gy = gray[(y + 1) * S + x] - gray[(y - 1) * S + x];
                grad[y * S + x] = (float) Math.hypot(gx, gy);
            }
        }
        float bestScore = 0f;
        int bestCx = S / 2, bestCy = S / 2, bestR = (int) (S * 0.42f);
        for (int r = (int) (S * 0.24f); r <= (int) (S * 0.46f); r += 4) {
            for (int cy = S / 2 - 14; cy <= S / 2 + 14; cy += 4) {
                for (int cx = S / 2 - 14; cx <= S / 2 + 14; cx += 4) {
                    float sum = 0f;
                    int samples = 24;
                    for (int k = 0; k < samples; k++) {
                        double ang = (2.0 * Math.PI * k) / samples;
                        int sx = (int) Math.round(cx + r * Math.cos(ang));
                        int sy = (int) Math.round(cy + r * Math.sin(ang));
                        if (sx >= 1 && sx < S - 1 && sy >= 1 && sy < S - 1) {
                            sum += grad[sy * S + sx];
                        }
                    }
                    float avg = sum / samples;
                    if (avg > bestScore) {
                        bestScore = avg;
                        bestCx = cx;
                        bestCy = cy;
                        bestR = r;
                    }
                }
            }
        }
        int cropX, cropY, cropSide;
        if (bestScore > 26f) {
            int cxReal = Math.round((bestCx / (float) S) * w);
            int cyReal = Math.round((bestCy / (float) S) * h);
            int rReal = Math.round((bestR / (float) S) * minSide * 1.04f);
            cropSide = Math.max(64, Math.min(minSide, rReal * 2));
            cropX = Math.max(0, Math.min(w - cropSide, cxReal - cropSide / 2));
            cropY = Math.max(0, Math.min(h - cropSide, cyReal - cropSide / 2));
        } else {
            cropSide = minSide;
            cropX = (w - cropSide) / 2;
            cropY = (h - cropSide) / 2;
        }
        Bitmap sq = Bitmap.createBitmap(src, cropX, cropY, cropSide, cropSide);
        Bitmap out = Bitmap.createScaledBitmap(sq, 1024, 1024, true);
        if (sq != out && sq != src) sq.recycle();
        return out;
    }

    private static void normalizeSlipmatFile(File file, boolean autoCropCircle) {
        try {
            BitmapFactory.Options opts = new BitmapFactory.Options();
            opts.inJustDecodeBounds = true;
            BitmapFactory.decodeFile(file.getAbsolutePath(), opts);
            int maxDim = Math.max(opts.outWidth, opts.outHeight);
            int sample = 1;
            while (maxDim / sample > 1600) sample *= 2;
            opts.inJustDecodeBounds = false;
            opts.inSampleSize = sample;
            Bitmap raw = BitmapFactory.decodeFile(file.getAbsolutePath(), opts);
            if (raw == null) return;
            ExifInterface exif = new ExifInterface(file.getAbsolutePath());
            int orient = exif.getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL);
            Matrix m = new Matrix();
            if (orient == ExifInterface.ORIENTATION_ROTATE_90) m.postRotate(90);
            else if (orient == ExifInterface.ORIENTATION_ROTATE_180) m.postRotate(180);
            else if (orient == ExifInterface.ORIENTATION_ROTATE_270) m.postRotate(270);
            Bitmap upright = (orient != ExifInterface.ORIENTATION_NORMAL)
                    ? Bitmap.createBitmap(raw, 0, 0, raw.getWidth(), raw.getHeight(), m, true)
                    : raw;
            Bitmap outBmp;
            if (autoCropCircle) {
                outBmp = autoFrameCircle1x1(upright);
            } else {
                // Keep 100% of original photo aspect ratio (NO premature crop!)
                int uw = upright.getWidth();
                int uh = upright.getHeight();
                int maxU = Math.max(uw, uh);
                if (maxU > 1600) {
                    float scale = 1600f / maxU;
                    outBmp = Bitmap.createScaledBitmap(
                            upright,
                            Math.max(1, Math.round(uw * scale)),
                            Math.max(1, Math.round(uh * scale)),
                            true);
                } else {
                    outBmp = upright;
                }
            }
            try (FileOutputStream fos = new FileOutputStream(file)) {
                outBmp.compress(Bitmap.CompressFormat.JPEG, 90, fos);
                fos.flush();
            }
            if (outBmp != upright && outBmp != raw) outBmp.recycle();
            if (upright != raw) upright.recycle();
            raw.recycle();
        } catch (Exception e) {
            Log.w(TAG, "Unable to normalize slipmat image", e);
        }
    }

    /// Fast in-app gallery listing (avoids leaving Mixxx / surfaceDestroyed flicker!)
    public static String listDeviceImagesJson(int limit) {
        final MainActivity act = sInstance;
        if (act == null) {
            return "[]";
        }
        int maxItems = Math.max(1, Math.min(limit > 0 ? limit : 80, 200));
        StringBuilder sb = new StringBuilder("[");
        String[] projection = new String[] {
            MediaStore.Images.Media.DATA,
            MediaStore.Images.Media.DISPLAY_NAME
        };
        try (Cursor cursor = act.getContentResolver().query(
                MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                projection,
                null,
                null,
                MediaStore.Images.Media.DATE_MODIFIED + " DESC")) {
            if (cursor != null) {
                int dataCol = cursor.getColumnIndex(MediaStore.Images.Media.DATA);
                int nameCol = cursor.getColumnIndex(MediaStore.Images.Media.DISPLAY_NAME);
                int added = 0;
                while (cursor.moveToNext() && added < maxItems) {
                    if (dataCol < 0) break;
                    String path = cursor.getString(dataCol);
                    if (path == null || path.isEmpty()) continue;
                    File f = new File(path);
                    if (!f.exists() || !f.canRead()) continue;
                    String name = (nameCol >= 0 && cursor.getString(nameCol) != null)
                            ? cursor.getString(nameCol)
                            : f.getName();
                    if (added > 0) sb.append(',');
                    sb.append("{\"path\":\"")
                      .append(escapeJson(path))
                      .append("\",\"name\":\"")
                      .append(escapeJson(name))
                      .append("\"}");
                    added++;
                }
            }
        } catch (Exception e) {
            Log.w(TAG, "Unable to list device images", e);
        }
        sb.append(']');
        return sb.toString();
    }

    private static String escapeJson(String s) {
        if (s == null) return "";
        return s.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", "").replace("\r", "");
    }

    /// Copies a locally picked image preserving 100% of its aspect ratio (EXIF fixed, no crop)
    public static String importLocalSlipmatNoCrop(String srcPath) {
        final MainActivity act = sInstance;
        if (act == null || srcPath == null || srcPath.isEmpty()) {
            return "";
        }
        try {
            File src = new File(srcPath.replace("file://", ""));
            if (!src.exists() || !src.canRead()) return "";
            File dir = new File(act.getFilesDir(), "slipmats");
            if (!dir.exists()) dir.mkdirs();
            File outFile = new File(dir, "slipmat_" + System.currentTimeMillis() + ".jpg");
            try (InputStream in = new java.io.FileInputStream(src);
                 FileOutputStream out = new FileOutputStream(outFile)) {
                byte[] buf = new byte[16384];
                int n;
                while ((n = in.read(buf)) > 0) {
                    out.write(buf, 0, n);
                }
                out.flush();
            }
            normalizeSlipmatFile(outFile, false);
            return "file://" + outFile.getAbsolutePath();
        } catch (Exception e) {
            Log.w(TAG, "Unable to import local slipmat", e);
            return "";
        }
    }

    /// Pure CPU crop (replaces QML grabToImage on hidden Item to prevent UI reset/flicker).
    /// Renders a 1024x1024 JPEG matching PreserveAspectFit * zoom + pan + rotDeg.
    public static String saveCroppedSlipmat(String srcUrl, float zoom, float panXNorm, float panYNorm, float rotDeg) {
        final MainActivity act = sInstance;
        if (act == null || srcUrl == null || srcUrl.isEmpty()) {
            return "";
        }
        try {
            File srcFile = new File(srcUrl.replace("file://", ""));
            if (!srcFile.exists() || !srcFile.canRead()) {
                return "";
            }
            android.graphics.Bitmap src = android.graphics.BitmapFactory.decodeFile(srcFile.getAbsolutePath());
            if (src == null) {
                return "";
            }
            final int outSize = 1024;
            android.graphics.Bitmap outBmp = android.graphics.Bitmap.createBitmap(
                    outSize, outSize, android.graphics.Bitmap.Config.ARGB_8888);
            android.graphics.Canvas canvas = new android.graphics.Canvas(outBmp);
            canvas.drawColor(android.graphics.Color.parseColor("#090C12"));

            float bw = src.getWidth();
            float bh = src.getHeight();
            float fitScale = Math.min((float) outSize / bw, (float) outSize / bh);
            float safeZoom = Math.max(0.5f, Math.min(4.0f, zoom));
            float totalScale = fitScale * safeZoom;

            android.graphics.Matrix m = new android.graphics.Matrix();
            m.postTranslate(-bw * 0.5f, -bh * 0.5f);
            m.postScale(totalScale, totalScale);
            if (Math.abs(rotDeg) > 0.01f) {
                m.postRotate(rotDeg);
            }
            m.postTranslate(outSize * 0.5f + panXNorm * outSize, outSize * 0.5f + panYNorm * outSize);

            android.graphics.Paint paint = new android.graphics.Paint(
                    android.graphics.Paint.ANTI_ALIAS_FLAG | android.graphics.Paint.FILTER_BITMAP_FLAG);
            canvas.drawBitmap(src, m, paint);
            src.recycle();

            File dir = new File(act.getFilesDir(), "slipmats");
            if (!dir.exists()) dir.mkdirs();
            File outFile = new File(dir, "slipmat_final_" + System.currentTimeMillis() + ".jpg");
            try (FileOutputStream fos = new FileOutputStream(outFile)) {
                outBmp.compress(android.graphics.Bitmap.CompressFormat.JPEG, 90, fos);
                fos.flush();
            }
            outBmp.recycle();
            return "file://" + outFile.getAbsolutePath();
        } catch (Throwable t) {
            Log.w(TAG, "Unable to save cropped slipmat", t);
            return "";
        }
    }

    public static String takePendingSlipmatPath() {
        String p = sPendingSlipmatPath;
        if (p != null && !p.isEmpty()) {
            sPendingSlipmatPath = "";
            return p;
        }
        return "";
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        if (requestCode == REQ_SLIPMAT_CAMERA) {
            if (resultCode == RESULT_OK) {
                if (data != null && data.hasExtra(SlipmatCameraActivity.EXTRA_OUTPUT_PATH)) {
                    String path = data.getStringExtra(SlipmatCameraActivity.EXTRA_OUTPUT_PATH);
                    if (path != null && !path.isEmpty() && new File(path).exists()) {
                        sPendingSlipmatPath = "file://" + path;
                    }
                } else if (sCameraOutputFile != null && sCameraOutputFile.exists() && sCameraOutputFile.length() > 0) {
                    normalizeSlipmatFile(sCameraOutputFile, true);
                    sPendingSlipmatPath = "file://" + sCameraOutputFile.getAbsolutePath();
                }
            }
            sCameraOutputFile = null;
            return;
        }
        if (requestCode == REQ_SLIPMAT_GALLERY) {
            if (resultCode == RESULT_OK && data != null && data.getData() != null) {
                final Uri srcUri = data.getData();
                try {
                    File dir = new File(getFilesDir(), "slipmats");
                    if (!dir.exists()) {
                        dir.mkdirs();
                    }
                    File outFile = new File(dir, "slipmat_" + System.currentTimeMillis() + ".jpg");
                    try (InputStream in = getContentResolver().openInputStream(srcUri);
                         FileOutputStream out = new FileOutputStream(outFile)) {
                        if (in != null) {
                            byte[] buf = new byte[16384];
                            int n;
                            while ((n = in.read(buf)) > 0) {
                                out.write(buf, 0, n);
                            }
                            out.flush();
                        }
                    }
                    if (outFile.exists() && outFile.length() > 0) {
                        normalizeSlipmatFile(outFile, false);
                        sPendingSlipmatPath = "file://" + outFile.getAbsolutePath();
                    }
                } catch (Exception e) {
                    Log.w(TAG, "Unable to copy picked slipmat image", e);
                }
            }
            return;
        }
        super.onActivityResult(requestCode, resultCode, data);
    }
}
