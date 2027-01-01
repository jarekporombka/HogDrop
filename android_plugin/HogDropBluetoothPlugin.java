// HogDrop - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
// If you use or enjoy this source code, feel free to buy me a coffee! :)
// https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

package com.jarekporombka.hogdrop;

import android.Manifest;
import android.annotation.SuppressLint;
import android.app.Activity;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothClass;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothManager;
import android.bluetooth.BluetoothServerSocket;
import android.bluetooth.BluetoothSocket;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.PackageManager;
import android.os.Build;
import android.util.Log;

import androidx.annotation.NonNull;
import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * Open-source Android Bluetooth Classic (RFCOMM) plugin for HogDrop (Godot 4.8).
 * Uses pure Android SDK Bluetooth APIs — zero Google Play Services, 100% F-Droid compatible.
 */
public class HogDropBluetoothPlugin extends GodotPlugin {
    private static final String TAG = "HogDropBT";
    private static final UUID HOGDROP_UUID = UUID.fromString("8b5d2e10-7c4a-4f3b-9e6d-2a1c8f4b3d90");
    private static final int REQ_BT_PERMISSIONS = 42427;

    private BluetoothAdapter adapter;
    private volatile boolean isRunning = false;
    private volatile boolean isHost = false;

    // Host state
    private BluetoothServerSocket serverSocket;
    private Thread acceptThread;
    private final AtomicInteger nextPeerId = new AtomicInteger(1);
    private final Map<Integer, PeerConnection> guestPeers = new ConcurrentHashMap<>();

    // Guest state
    private PeerConnection hostConnection;
    private BroadcastReceiver discoveryReceiver;
    private boolean receiverRegistered = false;
    private final Set<String> seenAddresses = new HashSet<>();

    private static class PeerConnection {
        final int peerId;
        final BluetoothSocket socket;
        final OutputStream out;
        volatile boolean active = true;

        PeerConnection(int peerId, BluetoothSocket socket) throws IOException {
            this.peerId = peerId;
            this.socket = socket;
            this.out = socket.getOutputStream();
        }

        synchronized void sendLine(String json) {
            if (!active) return;
            try {
                byte[] bytes = (json + "\n").getBytes(StandardCharsets.UTF_8);
                out.write(bytes);
                out.flush();
            } catch (IOException e) {
                active = false;
                close();
            }
        }

        void close() {
            active = false;
            try {
                socket.close();
            } catch (IOException ignored) {
            }
        }
    }

    public HogDropBluetoothPlugin(Godot godot) {
        super(godot);
        initAdapter();
    }

    private void initAdapter() {
        Activity act = getActivity();
        if (act == null) return;
        BluetoothManager mgr = (BluetoothManager) act.getSystemService(Context.BLUETOOTH_SERVICE);
        if (mgr != null) {
            adapter = mgr.getAdapter();
        }
        if (adapter == null) {
            adapter = BluetoothAdapter.getDefaultAdapter();
        }
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "HogDropBluetooth";
    }

    @NonNull
    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> signals = new HashSet<>();
        signals.add(new SignalInfo("permissions_result", Boolean.class));
        signals.add(new SignalInfo("bt_device_found", String.class, String.class, Boolean.class));
        signals.add(new SignalInfo("bt_peer_connected", Integer.class, String.class));
        signals.add(new SignalInfo("bt_peer_disconnected", Integer.class));
        signals.add(new SignalInfo("bt_connected_to_host", String.class));
        signals.add(new SignalInfo("bt_connection_failed", String.class));
        signals.add(new SignalInfo("bt_message_received", Integer.class, String.class));
        return signals;
    }

    @UsedByGodot
    public boolean isAvailable() {
        if (adapter == null) initAdapter();
        return adapter != null;
    }

    @UsedByGodot
    public boolean isEnabled() {
        if (adapter == null) initAdapter();
        return adapter != null && adapter.isEnabled();
    }

    private String[] getRequiredPermissions() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            return new String[]{
                    Manifest.permission.BLUETOOTH_SCAN,
                    Manifest.permission.BLUETOOTH_CONNECT,
                    Manifest.permission.BLUETOOTH_ADVERTISE
            };
        } else {
            return new String[]{
                    Manifest.permission.ACCESS_FINE_LOCATION
            };
        }
    }

    @UsedByGodot
    public boolean hasPermissions() {
        Activity act = getActivity();
        if (act == null) return false;
        for (String perm : getRequiredPermissions()) {
            if (ContextCompat.checkSelfPermission(act, perm) != PackageManager.PERMISSION_GRANTED) {
                return false;
            }
        }
        return true;
    }

    @UsedByGodot
    public void requestPermissions() {
        Activity act = getActivity();
        if (act == null) {
            emitSignal("permissions_result", false);
            return;
        }
        if (hasPermissions()) {
            emitSignal("permissions_result", true);
            return;
        }
        List<String> missing = new ArrayList<>();
        for (String perm : getRequiredPermissions()) {
            if (ContextCompat.checkSelfPermission(act, perm) != PackageManager.PERMISSION_GRANTED) {
                missing.add(perm);
            }
        }
        ActivityCompat.requestPermissions(act, missing.toArray(new String[0]), REQ_BT_PERMISSIONS);
    }

    @Override
    public void onMainRequestPermissionsResult(int requestCode, String[] permissions, int[] grantResults) {
        if (requestCode == REQ_BT_PERMISSIONS) {
            boolean allGranted = grantResults != null && grantResults.length > 0;
            if (grantResults != null) {
                for (int r : grantResults) {
                    if (r != PackageManager.PERMISSION_GRANTED) {
                        allGranted = false;
                        break;
                    }
                }
            }
            emitSignal("permissions_result", allGranted);
        }
    }

    /** Only show phones & tablets/computers — filter out headphones, watches, speakers, smart lamps, cars, etc. */
    @SuppressLint("MissingPermission")
    private boolean isPhoneOrTablet(BluetoothDevice dev) {
        if (dev == null) return false;
        BluetoothClass bc = dev.getBluetoothClass();
        if (bc == null) return false;
        int major = bc.getMajorDeviceClass();
        return major == BluetoothClass.Device.Major.PHONE
                || major == BluetoothClass.Device.Major.COMPUTER;
    }

    @SuppressLint("MissingPermission")
    @UsedByGodot
    public void requestDiscoverable() {
        Activity act = getActivity();
        if (act == null) return;
        try {
            Intent discoverIntent = new Intent(BluetoothAdapter.ACTION_REQUEST_DISCOVERABLE);
            discoverIntent.putExtra(BluetoothAdapter.EXTRA_DISCOVERABLE_DURATION, 180);
            act.startActivity(discoverIntent);
        } catch (Exception e) {
            Log.w(TAG, "Discoverable intent failed: " + e.getMessage());
        }
    }

    @SuppressLint("MissingPermission")
    @UsedByGodot
    public boolean startHost(String hostName) {
        stopAll();
        if (!isAvailable() || !hasPermissions()) {
            emitSignal("bt_connection_failed", "no_permission");
            return false;
        }

        requestDiscoverable();

        try {
            serverSocket = adapter.listenUsingInsecureRfcommWithServiceRecord("HogDrop", HOGDROP_UUID);
        } catch (Exception e) {
            Log.e(TAG, "listenUsingInsecureRfcomm failed: " + e.getMessage());
            emitSignal("bt_connection_failed", "listen_failed");
            return false;
        }

        isRunning = true;
        isHost = true;
        nextPeerId.set(1);

        acceptThread = new Thread(() -> {
            while (isRunning && serverSocket != null) {
                try {
                    BluetoothSocket socket = serverSocket.accept();
                    if (socket == null) continue;
                    if (!isRunning || guestPeers.size() >= 3) {
                        try { socket.close(); } catch (IOException ignored) {}
                        continue;
                    }
                    int pid = nextPeerId.getAndIncrement();
                    PeerConnection conn = new PeerConnection(pid, socket);
                    guestPeers.put(pid, conn);
                    String devName = "Guest";
                    try {
                        if (socket.getRemoteDevice() != null && socket.getRemoteDevice().getName() != null) {
                            devName = socket.getRemoteDevice().getName();
                        }
                    } catch (Exception ignored) {}
                    emitSignal("bt_peer_connected", pid, devName);
                    startReaderThread(conn, true);
                } catch (IOException e) {
                    if (isRunning) {
                        Log.w(TAG, "Accept loop ended: " + e.getMessage());
                    }
                    break;
                }
            }
        }, "HogDrop-BT-Accept");
        acceptThread.start();
        return true;
    }

    @SuppressLint("MissingPermission")
    @UsedByGodot
    public boolean startScan() {
        stopAll();
        if (!isAvailable() || !hasPermissions()) {
            emitSignal("bt_connection_failed", "no_permission");
            return false;
        }
        if (!adapter.isEnabled()) {
            Activity act = getActivity();
            if (act != null) {
                try {
                    act.startActivity(new Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE));
                } catch (Exception ignored) {}
            }
            emitSignal("bt_connection_failed", "bt_disabled");
            return false;
        }

        isRunning = true;
        isHost = false;
        seenAddresses.clear();

        // 1. Active discovery for nearby discoverable phones/tablets (shown FIRST!)
        Activity act = getActivity();
        if (act != null) {
            discoveryReceiver = new BroadcastReceiver() {
                @Override
                public void onReceive(Context context, Intent intent) {
                    if (BluetoothDevice.ACTION_FOUND.equals(intent.getAction())) {
                        BluetoothDevice dev = intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE);
                        if (dev != null && isPhoneOrTablet(dev)) {
                            String addr = dev.getAddress();
                            String name = dev.getName();
                            if (addr != null && name != null && !name.trim().isEmpty()) {
                                seenAddresses.add(addr);
                                emitSignal("bt_device_found", addr, name.trim(), true);
                            }
                        }
                    }
                }
            };
            IntentFilter filter = new IntentFilter(BluetoothDevice.ACTION_FOUND);
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                act.registerReceiver(discoveryReceiver, filter, Context.RECEIVER_EXPORTED);
            } else {
                act.registerReceiver(discoveryReceiver, filter);
            }
            receiverRegistered = true;
        }

        try {
            if (adapter.isDiscovering()) {
                adapter.cancelDiscovery();
            }
            adapter.startDiscovery();
        } catch (Exception e) {
            Log.w(TAG, "startDiscovery error: " + e.getMessage());
        }

        // 2. Also include paired phones/tablets ONLY (no headphones/watches/cars!)
        try {
            Set<BluetoothDevice> bonded = adapter.getBondedDevices();
            if (bonded != null) {
                for (BluetoothDevice dev : bonded) {
                    if (!isPhoneOrTablet(dev)) continue;
                    String addr = dev.getAddress();
                    String name = dev.getName();
                    if (addr != null && name != null && !name.trim().isEmpty() && !seenAddresses.contains(addr)) {
                        seenAddresses.add(addr);
                        emitSignal("bt_device_found", addr, name.trim(), false);
                    }
                }
            }
        } catch (Exception e) {
            Log.w(TAG, "Bonded scan error: " + e.getMessage());
        }
        return true;
    }

    @SuppressLint("MissingPermission")
    @UsedByGodot
    public void connectToHost(String address) {
        if (!isAvailable() || !hasPermissions()) {
            emitSignal("bt_connection_failed", "no_permission");
            return;
        }
        try {
            if (adapter.isDiscovering()) {
                adapter.cancelDiscovery();
            }
        } catch (Exception ignored) {}

        new Thread(() -> {
            try {
                BluetoothDevice device = adapter.getRemoteDevice(address);
                BluetoothSocket socket = device.createInsecureRfcommSocketToServiceRecord(HOGDROP_UUID);
                socket.connect();
                if (!isRunning) {
                    try { socket.close(); } catch (IOException ignored) {}
                    return;
                }
                hostConnection = new PeerConnection(0, socket);
                String hName = device.getName() != null ? device.getName() : "Host";
                emitSignal("bt_connected_to_host", hName);
                startReaderThread(hostConnection, false);
            } catch (Exception e) {
                Log.w(TAG, "connectToHost failed: " + e.getMessage());
                emitSignal("bt_connection_failed", "connect_failed");
            }
        }, "HogDrop-BT-Connect").start();
    }

    private void startReaderThread(PeerConnection conn, boolean isHostSide) {
        new Thread(() -> {
            try {
                BufferedReader reader = new BufferedReader(
                        new InputStreamReader(conn.socket.getInputStream(), StandardCharsets.UTF_8)
                );
                String line;
                while (isRunning && conn.active && (line = reader.readLine()) != null) {
                    String trimmed = line.trim();
                    if (!trimmed.isEmpty()) {
                        emitSignal("bt_message_received", conn.peerId, trimmed);
                    }
                }
            } catch (IOException ignored) {
            } finally {
                conn.close();
                if (isHostSide) {
                    guestPeers.remove(conn.peerId);
                } else if (hostConnection == conn) {
                    hostConnection = null;
                }
                if (isRunning) {
                    emitSignal("bt_peer_disconnected", conn.peerId);
                }
            }
        }, "HogDrop-BT-Read-" + conn.peerId).start();
    }

    @UsedByGodot
    public void sendToPeer(int peerId, String jsonLine) {
        PeerConnection conn = guestPeers.get(peerId);
        if (conn != null) {
            new Thread(() -> conn.sendLine(jsonLine)).start();
        }
    }

    @UsedByGodot
    public void broadcastToGuests(String jsonLine) {
        for (PeerConnection conn : guestPeers.values()) {
            new Thread(() -> conn.sendLine(jsonLine)).start();
        }
    }

    @UsedByGodot
    public void sendToHost(String jsonLine) {
        PeerConnection conn = hostConnection;
        if (conn != null) {
            new Thread(() -> conn.sendLine(jsonLine)).start();
        }
    }

    @SuppressLint("MissingPermission")
    @UsedByGodot
    public void stopAll() {
        isRunning = false;
        isHost = false;

        if (receiverRegistered && discoveryReceiver != null) {
            Activity act = getActivity();
            if (act != null) {
                try {
                    act.unregisterReceiver(discoveryReceiver);
                } catch (Exception ignored) {}
            }
            receiverRegistered = false;
            discoveryReceiver = null;
        }

        if (adapter != null && hasPermissions()) {
            try {
                if (adapter.isDiscovering()) {
                    adapter.cancelDiscovery();
                }
            } catch (Exception ignored) {}
        }

        if (serverSocket != null) {
            try { serverSocket.close(); } catch (IOException ignored) {}
            serverSocket = null;
        }

        for (PeerConnection conn : guestPeers.values()) {
            conn.close();
        }
        guestPeers.clear();

        if (hostConnection != null) {
            hostConnection.close();
            hostConnection = null;
        }
        seenAddresses.clear();
    }

    @Override
    public void onMainDestroy() {
        stopAll();
        super.onMainDestroy();
    }
}
