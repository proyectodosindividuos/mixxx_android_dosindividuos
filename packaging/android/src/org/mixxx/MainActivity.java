package org.mixxx;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.hardware.usb.UsbManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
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

    @Override
    public void onResume() {
        super.onResume();
        UsbPermission.onActivityResumed(this);
        applyImmersiveCutoutMode();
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
                File dir = new File(act.getFilesDir(), "slipmats");
                if (!dir.exists()) {
                    dir.mkdirs();
                }
                File outFile = new File(dir, "slipmat_cam_" + System.currentTimeMillis() + ".jpg");
                sCameraOutputFile = outFile;
                Uri uri = FileProvider.getUriForFile(act, act.getPackageName() + ".updateprovider", outFile);
                Intent camIntent = new Intent(MediaStore.ACTION_IMAGE_CAPTURE);
                camIntent.putExtra(MediaStore.EXTRA_OUTPUT, uri);
                camIntent.addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION | Intent.FLAG_GRANT_READ_URI_PERMISSION);
                act.startActivityForResult(camIntent, REQ_SLIPMAT_CAMERA);
            } catch (Exception e) {
                Log.w(TAG, "Unable to open camera", e);
            }
        });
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
            if (resultCode == RESULT_OK && sCameraOutputFile != null && sCameraOutputFile.exists() && sCameraOutputFile.length() > 0) {
                sPendingSlipmatPath = "file://" + sCameraOutputFile.getAbsolutePath();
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
                            sPendingSlipmatPath = "file://" + outFile.getAbsolutePath();
                        }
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
