package org.mixxx;

import android.content.Context;
import android.media.AudioAttributes;
import android.media.AudioDeviceCallback;
import android.media.AudioDeviceInfo;
import android.media.AudioManager;
import android.os.Build;
import android.os.Handler;
import android.os.HandlerThread;
import android.util.Log;

import java.util.List;

/// Helpers for the Android audio system used by SoundManager.
public class AudioHelper {
    private static final String TAG = "MixxxAudio";
    private static boolean sCallbackRegistered = false;

    private static native void audioDevicesChanged();

    private static boolean isExternalRouteDevice(AudioDeviceInfo device) {
        if (device == null || !device.isSink()) {
            return false;
        }
        int type = device.getType();
        return type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP
                || type == AudioDeviceInfo.TYPE_BLE_HEADSET
                || type == AudioDeviceInfo.TYPE_BLE_SPEAKER
                || type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES
                || type == AudioDeviceInfo.TYPE_WIRED_HEADSET;
    }

    private static void notifyAudioDevicesChanged() {
        try {
            audioDevicesChanged();
        } catch (UnsatisfiedLinkError e) {
            Log.v(TAG, "Native library not loaded yet, skipping audio route rescan");
        }
    }

    public static synchronized void registerAudioDeviceCallback(Context context) {
        if (sCallbackRegistered || context == null) {
            return;
        }
        AudioManager audioManager =
                (AudioManager) context.getSystemService(Context.AUDIO_SERVICE);
        if (audioManager == null) {
            return;
        }
        HandlerThread thread = new HandlerThread("MixxxAudioCallbacks");
        thread.start();
        Handler handler = new Handler(thread.getLooper());
        audioManager.registerAudioDeviceCallback(new AudioDeviceCallback() {
            @Override
            public void onAudioDevicesAdded(AudioDeviceInfo[] addedDevices) {
                for (AudioDeviceInfo device : addedDevices) {
                    if (isExternalRouteDevice(device)) {
                        Log.i(TAG, "Audio output added: " + device.getProductName()
                                + " (type=" + device.getType() + ")");
                        notifyAudioDevicesChanged();
                        return;
                    }
                }
            }

            @Override
            public void onAudioDevicesRemoved(AudioDeviceInfo[] removedDevices) {
                for (AudioDeviceInfo device : removedDevices) {
                    if (isExternalRouteDevice(device)) {
                        Log.i(TAG, "Audio output removed: " + device.getProductName()
                                + " (type=" + device.getType() + ")");
                        notifyAudioDevicesChanged();
                        return;
                    }
                }
            }
        }, handler);
        sCallbackRegistered = true;
        Log.i(TAG, "Registered AudioDeviceCallback for Bluetooth/wired hotplug");
    }

    /// Android applies the media volume to USB sound cards in software, so a
    /// DJ controller plays at e.g. -26 dB with the volume at half. DJ
    /// controllers have their own master and headphone level knobs, so the
    /// media volume is raised to the maximum while it is routed only to USB.
    /// Returns true if the volume was changed.
    public static boolean maximizeMediaVolumeForUsb(Context context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            // Without getAudioDevicesForAttributes the routing can't be
            // verified, and raising the volume of the speaker could be harmful.
            return false;
        }
        AudioManager audioManager =
                (AudioManager) context.getSystemService(Context.AUDIO_SERVICE);
        if (audioManager == null) {
            return false;
        }
        AudioAttributes attributes = new AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                .build();
        List<AudioDeviceInfo> devices = audioManager.getAudioDevicesForAttributes(attributes);
        if (devices == null || devices.isEmpty()) {
            return false;
        }
        for (AudioDeviceInfo device : devices) {
            int type = device.getType();
            if (type != AudioDeviceInfo.TYPE_USB_DEVICE
                    && type != AudioDeviceInfo.TYPE_USB_HEADSET
                    && type != AudioDeviceInfo.TYPE_USB_ACCESSORY) {
                Log.i(TAG, "Media is not routed to USB only, keeping the volume");
                return false;
            }
        }
        int max = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC);
        int current = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC);
        if (current >= max) {
            return false;
        }
        try {
            audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, max, AudioManager.FLAG_SHOW_UI);
        } catch (SecurityException e) {
            // e.g. Do Not Disturb restrictions
            Log.w(TAG, "Unable to change the media volume: " + e.toString());
            return false;
        }
        Log.i(TAG, "Raised the USB media volume from " + current + " to " + max);
        return true;
    }
}
