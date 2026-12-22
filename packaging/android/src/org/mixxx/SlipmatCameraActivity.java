package org.mixxx;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.SurfaceTexture;
import android.hardware.camera2.CameraAccessException;
import android.hardware.camera2.CameraCaptureSession;
import android.hardware.camera2.CameraCharacteristics;
import android.hardware.camera2.CameraDevice;
import android.hardware.camera2.CameraManager;
import android.hardware.camera2.CaptureRequest;
import android.os.Bundle;
import android.os.Handler;
import android.os.HandlerThread;
import android.util.Log;
import android.view.Gravity;
import android.view.Surface;
import android.view.TextureView;
import android.view.View;
import android.widget.FrameLayout;
import android.widget.TextView;
import android.widget.Toast;

import androidx.annotation.NonNull;

import java.io.File;
import java.io.FileOutputStream;
import java.util.Collections;

/**
 * Lightweight in-app Camera2 viewfinder with a live 1:1 circular slipmat guide
 * (dimmed exterior, cyan circle ring, and center spindle dot).
 * Zero external dependencies.
 */
public class SlipmatCameraActivity extends Activity {
    private static final String TAG = "SlipmatCameraActivity";
    private static final int REQ_CAMERA_PERM = 9201;
    public static final String EXTRA_OUTPUT_PATH = "output_path";

    private TextureView mTextureView;
    private CameraDevice mCameraDevice;
    private CameraCaptureSession mCaptureSession;
    private CaptureRequest.Builder mPreviewRequestBuilder;
    private HandlerThread mBackgroundThread;
    private Handler mBackgroundHandler;
    private boolean mCapturing = false;

    private static class CircleGuideView extends View {
        private final Paint mDimPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final Paint mRingPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final Paint mDotPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final Path mPath = new Path();

        CircleGuideView(Context ctx) {
            super(ctx);
            mDimPaint.setColor(Color.argb(175, 6, 8, 13));
            mDimPaint.setStyle(Paint.Style.FILL);
            mRingPaint.setColor(Color.parseColor("#38BDF8"));
            mRingPaint.setStyle(Paint.Style.STROKE);
            mRingPaint.setStrokeWidth(6f);
            mDotPaint.setColor(Color.argb(230, 56, 189, 248));
            mDotPaint.setStyle(Paint.Style.FILL);
        }

        @Override
        protected void onDraw(@NonNull Canvas canvas) {
            super.onDraw(canvas);
            float w = getWidth();
            float h = getHeight();
            float cx = w * 0.5f;
            float cy = h * 0.5f;
            float r = Math.min(w, h) * 0.42f;

            mPath.reset();
            mPath.addRect(0, 0, w, h, Path.Direction.CW);
            mPath.addCircle(cx, cy, r, Path.Direction.CCW);
            canvas.drawPath(mPath, mDimPaint);

            canvas.drawCircle(cx, cy, r, mRingPaint);
            // Center spindle guide dot + hairline crosshair
            canvas.drawCircle(cx, cy, Math.max(8f, r * 0.045f), mDotPaint);
            canvas.drawLine(cx - 18f, cy, cx + 18f, cy, mRingPaint);
            canvas.drawLine(cx, cy - 18f, cx, cy + 18f, mRingPaint);
        }
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        FrameLayout root = new FrameLayout(this);
        root.setBackgroundColor(Color.BLACK);

        mTextureView = new TextureView(this);
        root.addView(mTextureView, new FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT));

        CircleGuideView guide = new CircleGuideView(this);
        root.addView(guide, new FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT));

        // Hint label at top
        TextView hint = new TextView(this);
        hint.setText("Encuadra el círculo dentro del aro");
        hint.setTextColor(Color.parseColor("#E0F7FF"));
        hint.setTextSize(14f);
        hint.setPadding(24, 12, 24, 12);
        hint.setBackgroundColor(Color.argb(140, 12, 16, 23));
        FrameLayout.LayoutParams hintLp = new FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.TOP | Gravity.CENTER_HORIZONTAL);
        hintLp.topMargin = 24;
        root.addView(hint, hintLp);

        // Cancel button (top-left)
        TextView cancelBtn = new TextView(this);
        cancelBtn.setText("Cancelar");
        cancelBtn.setTextColor(Color.WHITE);
        cancelBtn.setTextSize(13f);
        cancelBtn.setPadding(28, 16, 28, 16);
        cancelBtn.setBackgroundColor(Color.argb(180, 30, 36, 48));
        cancelBtn.setOnClickListener(v -> {
            setResult(RESULT_CANCELED);
            finish();
        });
        FrameLayout.LayoutParams cancelLp = new FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.TOP | Gravity.LEFT);
        cancelLp.leftMargin = 28;
        cancelLp.topMargin = 24;
        root.addView(cancelBtn, cancelLp);

        // Shutter button (right-center for landscape ergonomics)
        View shutter = new View(this) {
            private final Paint pOuter = new Paint(Paint.ANTI_ALIAS_FLAG);
            private final Paint pInner = new Paint(Paint.ANTI_ALIAS_FLAG);
            {
                pOuter.setColor(Color.parseColor("#38BDF8"));
                pOuter.setStyle(Paint.Style.STROKE);
                pOuter.setStrokeWidth(8f);
                pInner.setColor(Color.WHITE);
                pInner.setStyle(Paint.Style.FILL);
            }
            @Override
            protected void onDraw(@NonNull Canvas c) {
                float cx = getWidth() * 0.5f;
                float cy = getHeight() * 0.5f;
                float r = Math.min(cx, cy) - 8f;
                c.drawCircle(cx, cy, r, pOuter);
                c.drawCircle(cx, cy, r - 12f, pInner);
            }
        };
        shutter.setOnClickListener(v -> captureCurrentFrame());
        int shutterSize = (int) (getResources().getDisplayMetrics().density * 72);
        FrameLayout.LayoutParams shutterLp = new FrameLayout.LayoutParams(
                shutterSize, shutterSize, Gravity.RIGHT | Gravity.CENTER_VERTICAL);
        shutterLp.rightMargin = 42;
        root.addView(shutter, shutterLp);

        setContentView(root);
    }

    @Override
    protected void onResume() {
        super.onResume();
        startBackgroundThread();
        if (checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(new String[]{Manifest.permission.CAMERA}, REQ_CAMERA_PERM);
            return;
        }
        if (mTextureView.isAvailable()) {
            openCamera();
        } else {
            mTextureView.setSurfaceTextureListener(new TextureView.SurfaceTextureListener() {
                @Override
                public void onSurfaceTextureAvailable(@NonNull SurfaceTexture surface, int width, int height) {
                    openCamera();
                }
                @Override public void onSurfaceTextureSizeChanged(@NonNull SurfaceTexture surface, int width, int height) {}
                @Override public boolean onSurfaceTextureDestroyed(@NonNull SurfaceTexture surface) { return true; }
                @Override public void onSurfaceTextureUpdated(@NonNull SurfaceTexture surface) {}
            });
        }
    }

    @Override
    protected void onPause() {
        closeCamera();
        stopBackgroundThread();
        super.onPause();
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, @NonNull String[] permissions, @NonNull int[] grantResults) {
        if (requestCode == REQ_CAMERA_PERM) {
            if (grantResults.length > 0 && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                if (mTextureView.isAvailable()) {
                    openCamera();
                }
            } else {
                Toast.makeText(this, "Se requiere permiso de cámara para encuadrar el slipmat", Toast.LENGTH_SHORT).show();
                setResult(RESULT_CANCELED);
                finish();
            }
            return;
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
    }

    private void startBackgroundThread() {
        if (mBackgroundThread != null) return;
        mBackgroundThread = new HandlerThread("SlipmatCameraThread");
        mBackgroundThread.start();
        mBackgroundHandler = new Handler(mBackgroundThread.getLooper());
    }

    private void stopBackgroundThread() {
        if (mBackgroundThread == null) return;
        mBackgroundThread.quitSafely();
        try {
            mBackgroundThread.join();
        } catch (InterruptedException ignored) {}
        mBackgroundThread = null;
        mBackgroundHandler = null;
    }

    private void openCamera() {
        CameraManager mgr = (CameraManager) getSystemService(Context.CAMERA_SERVICE);
        if (mgr == null) {
            setResult(RESULT_CANCELED);
            finish();
            return;
        }
        try {
            String targetId = null;
            for (String id : mgr.getCameraIdList()) {
                CameraCharacteristics c = mgr.getCameraCharacteristics(id);
                Integer facing = c.get(CameraCharacteristics.LENS_FACING);
                if (facing != null && facing == CameraCharacteristics.LENS_FACING_BACK) {
                    targetId = id;
                    break;
                }
            }
            if (targetId == null && mgr.getCameraIdList().length > 0) {
                targetId = mgr.getCameraIdList()[0];
            }
            if (targetId == null) {
                setResult(RESULT_CANCELED);
                finish();
                return;
            }
            if (checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
                return;
            }
            mgr.openCamera(targetId, new CameraDevice.StateCallback() {
                @Override
                public void onOpened(@NonNull CameraDevice camera) {
                    mCameraDevice = camera;
                    startPreview();
                }
                @Override
                public void onDisconnected(@NonNull CameraDevice camera) {
                    camera.close();
                    mCameraDevice = null;
                }
                @Override
                public void onError(@NonNull CameraDevice camera, int error) {
                    camera.close();
                    mCameraDevice = null;
                    setResult(RESULT_CANCELED);
                    finish();
                }
            }, mBackgroundHandler);
        } catch (CameraAccessException e) {
            Log.w(TAG, "Camera access error", e);
            setResult(RESULT_CANCELED);
            finish();
        }
    }

    private void startPreview() {
        if (mCameraDevice == null || !mTextureView.isAvailable()) return;
        try {
            SurfaceTexture st = mTextureView.getSurfaceTexture();
            if (st == null) return;
            st.setDefaultBufferSize(Math.max(640, mTextureView.getWidth()), Math.max(480, mTextureView.getHeight()));
            Surface surface = new Surface(st);
            mPreviewRequestBuilder = mCameraDevice.createCaptureRequest(CameraDevice.TEMPLATE_PREVIEW);
            mPreviewRequestBuilder.addTarget(surface);
            mPreviewRequestBuilder.set(CaptureRequest.CONTROL_AF_MODE, CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_PICTURE);
            mCameraDevice.createCaptureSession(Collections.singletonList(surface), new CameraCaptureSession.StateCallback() {
                @Override
                public void onConfigured(@NonNull CameraCaptureSession session) {
                    if (mCameraDevice == null) return;
                    mCaptureSession = session;
                    try {
                        session.setRepeatingRequest(mPreviewRequestBuilder.build(), null, mBackgroundHandler);
                    } catch (CameraAccessException e) {
                        Log.w(TAG, "Preview request error", e);
                    }
                }
                @Override
                public void onConfigureFailed(@NonNull CameraCaptureSession session) {
                    setResult(RESULT_CANCELED);
                    finish();
                }
            }, mBackgroundHandler);
        } catch (CameraAccessException e) {
            Log.w(TAG, "Unable to start camera preview", e);
        }
    }

    private void closeCamera() {
        if (mCaptureSession != null) {
            mCaptureSession.close();
            mCaptureSession = null;
        }
        if (mCameraDevice != null) {
            mCameraDevice.close();
            mCameraDevice = null;
        }
    }

    private void captureCurrentFrame() {
        if (mCapturing || !mTextureView.isAvailable()) return;
        mCapturing = true;
        Bitmap raw = mTextureView.getBitmap();
        if (raw == null) {
            mCapturing = false;
            return;
        }
        try {
            int w = raw.getWidth();
            int h = raw.getHeight();
            int side = Math.round(Math.min(w, h) * 0.84f);
            int x0 = Math.max(0, (w - side) / 2);
            int y0 = Math.max(0, (h - side) / 2);
            side = Math.min(side, Math.min(w - x0, h - y0));
            Bitmap cropped = Bitmap.createBitmap(raw, x0, y0, side, side);
            Bitmap finalBmp = Bitmap.createScaledBitmap(cropped, 1024, 1024, true);

            File dir = new File(getFilesDir(), "slipmats");
            if (!dir.exists()) {
                dir.mkdirs();
            }
            File outFile = new File(dir, "slipmat_cam_" + System.currentTimeMillis() + ".jpg");
            try (FileOutputStream fos = new FileOutputStream(outFile)) {
                finalBmp.compress(Bitmap.CompressFormat.JPEG, 92, fos);
                fos.flush();
            }
            if (cropped != finalBmp && cropped != raw) cropped.recycle();
            if (finalBmp != raw) finalBmp.recycle();
            raw.recycle();

            Intent res = new Intent();
            res.putExtra(EXTRA_OUTPUT_PATH, outFile.getAbsolutePath());
            setResult(RESULT_OK, res);
            finish();
        } catch (Exception e) {
            Log.w(TAG, "Failed capturing slipmat frame", e);
            mCapturing = false;
            Toast.makeText(this, "No se pudo guardar la foto", Toast.LENGTH_SHORT).show();
        }
    }
}
