package org.mixxx;

import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.hardware.usb.UsbDevice;
import android.hardware.usb.UsbDeviceConnection;
import android.hardware.usb.UsbInterface;
import android.hardware.usb.UsbManager;
import android.os.Build;
import android.util.Log;

public class UdmxHelper {
    private static final String TAG = "MixxxUdmx";
    private static final String ACTION_USB_PERMISSION = "org.mixxx.permissions.UDMX_PERMISSION";
    private static final int UDMX_VID = 0x16C0;
    private static final int UDMX_PID = 0x05DC;
    private static final int CMD_SET_CHANNEL_RANGE = 0x02;
    private static final int USB_REQUEST_TYPE_VENDOR_OUT = 0x40;

    private static UsbDevice sDevice = null;
    private static UsbDeviceConnection sConnection = null;
    private static UsbInterface sInterface = null;

    public static synchronized boolean isConnected() {
        return sConnection != null && sDevice != null;
    }

    public static synchronized String deviceName() {
        if (sDevice == null) {
            return "";
        }
        String name = sDevice.getProductName();
        return (name != null && !name.isEmpty()) ? name : "uDMX USB";
    }

    public static synchronized boolean connect(Context ctx) {
        if (ctx == null) {
            return false;
        }
        UsbManager manager = (UsbManager) ctx.getSystemService(Context.USB_SERVICE);
        if (manager == null) {
            return false;
        }

        UsbDevice target = null;
        for (UsbDevice dev : manager.getDeviceList().values()) {
            if (dev.getVendorId() == UDMX_VID && dev.getProductId() == UDMX_PID) {
                target = dev;
                break;
            }
        }
        if (target == null) {
            disconnect();
            return false;
        }

        if (!manager.hasPermission(target)) {
            int flags = PendingIntent.FLAG_UPDATE_CURRENT;
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                flags |= PendingIntent.FLAG_MUTABLE;
            }
            Intent intent = new Intent(ACTION_USB_PERMISSION);
            intent.setPackage(ctx.getPackageName());
            PendingIntent pi = PendingIntent.getBroadcast(ctx, 0, intent, flags);
            manager.requestPermission(target, pi);
            Log.i(TAG, "Requested USB permission for uDMX");
            return false;
        }

        if (sConnection != null && sDevice != null && sDevice.getDeviceId() == target.getDeviceId()) {
            return true;
        }

        disconnect();
        UsbDeviceConnection conn = manager.openDevice(target);
        if (conn == null) {
            Log.w(TAG, "Failed to open uDMX device");
            return false;
        }
        if (target.getInterfaceCount() > 0) {
            UsbInterface intf = target.getInterface(0);
            if (!conn.claimInterface(intf, true)) {
                Log.w(TAG, "Failed to claim uDMX interface 0");
                conn.close();
                return false;
            }
            sInterface = intf;
        }
        sDevice = target;
        sConnection = conn;
        Log.i(TAG, "Connected to uDMX: " + deviceName());
        return true;
    }

    public static synchronized void disconnect() {
        if (sConnection != null) {
            if (sInterface != null) {
                try {
                    sConnection.releaseInterface(sInterface);
                } catch (Exception ignored) {
                }
            }
            try {
                sConnection.close();
            } catch (Exception ignored) {
            }
        }
        sConnection = null;
        sInterface = null;
        sDevice = null;
    }

    public static synchronized boolean sendUniverse(byte[] universe) {
        if (sConnection == null || universe == null || universe.length == 0) {
            return false;
        }
        int len = Math.min(universe.length, 512);
        int res = sConnection.controlTransfer(
                USB_REQUEST_TYPE_VENDOR_OUT,
                CMD_SET_CHANNEL_RANGE,
                len,
                0,
                universe,
                len,
                50);
        if (res < 0) {
            Log.w(TAG, "uDMX controlTransfer failed: " + res);
            disconnect();
            return false;
        }
        return true;
    }
}
