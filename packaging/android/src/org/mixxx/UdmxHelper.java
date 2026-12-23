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

    public static boolean isDevicePresent(Context ctx) {
        if (ctx == null) {
            return false;
        }
        UsbManager manager = (UsbManager) ctx.getSystemService(Context.USB_SERVICE);
        if (manager == null) {
            return false;
        }
        for (UsbDevice dev : manager.getDeviceList().values()) {
            if (dev.getVendorId() == UDMX_VID && dev.getProductId() == UDMX_PID) {
                return true;
            }
        }
        return false;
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

    private static final int CMD_SET_SINGLE_CHANNEL = 0x01;
    private static volatile int sLastTransferBytes = 0;
    private static volatile boolean sLastTransferOk = true;
    private static final Object sQueueLock = new Object();
    private static byte[] sPendingUniverse = null;
    private static boolean sWorkerStarted = false;

    public static int lastTransferBytes() {
        return sLastTransferBytes;
    }

    private static void ensureWorkerStarted() {
        synchronized (sQueueLock) {
            if (sWorkerStarted) {
                return;
            }
            sWorkerStarted = true;
            Thread worker = new Thread(() -> {
                while (true) {
                    byte[] frame;
                    synchronized (sQueueLock) {
                        while (sPendingUniverse == null) {
                            try {
                                sQueueLock.wait();
                            } catch (InterruptedException ignored) {
                            }
                        }
                        frame = sPendingUniverse;
                        sPendingUniverse = null;
                    }
                    sLastTransferOk = sendUniverseBlocking(frame);
                }
            }, "uDMX-Worker");
            worker.setDaemon(true);
            worker.start();
        }
    }

    public static boolean sendUniverse(byte[] universe) {
        if (sConnection == null || universe == null || universe.length == 0) {
            return false;
        }
        if (!sLastTransferOk) {
            sLastTransferOk = true;
            return false;
        }
        ensureWorkerStarted();
        byte[] copy = new byte[Math.min(universe.length, 512)];
        System.arraycopy(universe, 0, copy, 0, copy.length);
        synchronized (sQueueLock) {
            sPendingUniverse = copy;
            sQueueLock.notifyAll();
        }
        return true;
    }

    private static synchronized boolean sendUniverseBlocking(byte[] universe) {
        if (sConnection == null || universe == null || universe.length == 0) {
            return false;
        }
        int maxLen = 32;
        int limit = Math.min(universe.length, 512);
        for (int i = limit - 1; i >= 32; --i) {
            if (universe[i] != 0) {
                maxLen = i + 1;
                break;
            }
        }
        final int chunkSize = 64;
        for (int offset = 0; offset < maxLen; offset += chunkSize) {
            int len = Math.min(chunkSize, maxLen - offset);
            byte[] chunk = new byte[len];
            System.arraycopy(universe, offset, chunk, 0, len);
            int res = sConnection.controlTransfer(
                    USB_REQUEST_TYPE_VENDOR_OUT,
                    CMD_SET_CHANNEL_RANGE,
                    len,
                    offset,
                    chunk,
                    len,
                    200);
            if (res < 0) {
                int singleOk = 0;
                for (int ch = 0; ch < Math.min(len, 17); ++ch) {
                    int val = chunk[ch] & 0xFF;
                    int r1 = sConnection.controlTransfer(
                            USB_REQUEST_TYPE_VENDOR_OUT,
                            CMD_SET_SINGLE_CHANNEL,
                            val,
                            offset + ch,
                            null,
                            0,
                            100);
                    if (r1 >= 0) {
                        singleOk++;
                    }
                }
                if (singleOk == 0) {
                    Log.w(TAG, "uDMX controlTransfer failed at offset " + offset + ": " + res);
                    sLastTransferBytes = res;
                    disconnect();
                    return false;
                }
                sLastTransferBytes = singleOk;
            } else {
                sLastTransferBytes = res;
            }
        }
        return true;
    }
}
