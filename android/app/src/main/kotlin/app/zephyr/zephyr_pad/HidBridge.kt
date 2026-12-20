package app.zephyr.zephyr_pad

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothHidDevice
import android.bluetooth.BluetoothHidDeviceAppQosSettings
import android.bluetooth.BluetoothHidDeviceAppSdpSettings
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.plugin.common.BasicMessageChannel
import io.flutter.plugin.common.BinaryCodec
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executor
import java.util.concurrent.atomic.AtomicReference

/**
 * Registers the phone as a Bluetooth HID gamepad and streams input reports with
 * "latest wins" coalescing: if the radio is slower than the touchscreen, stale
 * reports are dropped instead of queued, so latency never accumulates.
 */
@SuppressLint("MissingPermission")
class HidBridge(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    private val main = Handler(Looper.getMainLooper())
    private val sender = HandlerThread("zephyr-hid-sender").apply {
        priority = Thread.MAX_PRIORITY
        start()
    }
    private val senderHandler = Handler(sender.looper)
    private val sdpExecutor = Executor { senderHandler.post(it) }

    private val adapter: BluetoothAdapter? =
        (activity.getSystemService(Activity.BLUETOOTH_SERVICE) as? BluetoothManager)?.adapter

    private var hid: BluetoothHidDevice? = null
    private var registered = false
    private var host: BluetoothDevice? = null
    private var events: EventChannel.EventSink? = null
    private var pendingPermission: MethodChannel.Result? = null
    private var ble: BleHid? = null
    @Volatile private var rumbleEnabled = true
    private val vibrator: Vibrator? =
        if (Build.VERSION.SDK_INT >= 31)
            (activity.getSystemService(Activity.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
        else @Suppress("DEPRECATION") (activity.getSystemService(Activity.VIBRATOR_SERVICE) as? Vibrator)

    private val latest = AtomicReference<ByteArray?>(null)
    @Volatile private var lastSent: ByteArray = ByteArray(REPORT_SIZE)

    init {
        MethodChannel(messenger, "zephyr/hid").setMethodCallHandler(this)
        EventChannel(messenger, "zephyr/hid/events").setStreamHandler(this)
        BasicMessageChannel(messenger, "zephyr/hid/report", BinaryCodec.INSTANCE)
            .setMessageHandler { msg, reply ->
                if (msg != null) {
                    val bytes = ByteArray(msg.remaining())
                    msg.get(bytes)
                    submit(bytes)
                }
                reply.reply(null)
            }
    }

    // ---- permissions -----------------------------------------------------

    private fun hasPermission(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            (activity.checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) ==
                PackageManager.PERMISSION_GRANTED)

    fun onPermissionResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != REQ_PERM) return
        val ok = grantResults.isNotEmpty() && grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        pendingPermission?.success(ok)
        pendingPermission = null
    }

    // ---- method channel --------------------------------------------------

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> result.success(
                mapOf(
                    "supported" to (adapter != null && Build.VERSION.SDK_INT >= 28),
                    "enabled" to (adapter?.isEnabled == true),
                    "permission" to hasPermission(),
                    "registered" to (registered || ble != null),
                )
            )
            "requestPermission" -> {
                if (hasPermission()) {
                    result.success(true)
                } else {
                    pendingPermission = result
                    activity.requestPermissions(
                        arrayOf(
                            Manifest.permission.BLUETOOTH_CONNECT,
                            Manifest.permission.BLUETOOTH_ADVERTISE,
                        ),
                        REQ_PERM,
                    )
                }
            }
            "originalName" -> {
                // Remember the phone's real Bluetooth name the first time, so renaming never stacks.
                val prefs = activity.getSharedPreferences("zephyr", Activity.MODE_PRIVATE)
                var orig = prefs.getString("origName", null)
                val cur = adapter?.name
                if (orig == null && cur != null && !cur.startsWith("Zephyr Pad")) {
                    orig = cur
                    prefs.edit().putString("origName", cur).apply()
                }
                result.success(orig ?: cur ?: android.os.Build.MODEL)
            }
            "setName" -> {
                val n = call.argument<String>("name")
                val ok = n != null && hasPermission() && adapter?.setName(n) == true
                result.success(ok)
            }
            "start" -> {
                val n = call.argument<String>("name") ?: "Zephyr Pad"
                if (call.argument<Boolean>("xinput") ?: true) startBle() else start(n)
                result.success(null)
            }
            "setRumble" -> {
                rumbleEnabled = call.argument<Boolean>("enabled") ?: true
                if (!rumbleEnabled) vibrator?.cancel()
                result.success(null)
            }
            "stop" -> { stop(); result.success(null) }
            "pairedDevices" -> result.success(
                adapter?.bondedDevices?.map {
                    mapOf(
                        "name" to (it.name ?: it.address),
                        "address" to it.address,
                        "major" to (it.bluetoothClass?.majorDeviceClass ?: 0),
                    )
                } ?: emptyList<Any>()
            )
            "connect" -> {
                val addr = call.argument<String>("address")
                val dev = addr?.let { runCatching { adapter?.getRemoteDevice(it) }.getOrNull() }
                val ok = dev != null && registered && hid?.connect(dev) == true
                if (ok) emit("connecting", dev)
                result.success(ok)
            }
            "disconnect" -> {
                ble?.disconnect()
                host?.let { hid?.disconnect(it) }
                result.success(null)
            }
            "discoverable" -> {
                activity.startActivity(
                    Intent(BluetoothAdapter.ACTION_REQUEST_DISCOVERABLE)
                        .putExtra(BluetoothAdapter.EXTRA_DISCOVERABLE_DURATION, 300)
                )
                result.success(null)
            }
            "openBluetoothSettings" -> {
                activity.startActivity(Intent(android.provider.Settings.ACTION_BLUETOOTH_SETTINGS))
                result.success(null)
            }

            else -> result.notImplemented()
        }
    }

    override fun onListen(args: Any?, sink: EventChannel.EventSink?) { events = sink }
    override fun onCancel(args: Any?) { events = null }

    // ---- HID profile -----------------------------------------------------

    private fun start(name: String) {
        ble?.stop(); ble = null
        if (adapter == null || !adapter.isEnabled || !hasPermission() || hid != null) return
        adapter.getProfileProxy(activity, object : BluetoothProfile.ServiceListener {
            override fun onServiceConnected(profile: Int, proxy: BluetoothProfile) {
                if (profile != BluetoothProfile.HID_DEVICE) return
                val dev = proxy as BluetoothHidDevice
                hid = dev
                val sdp = BluetoothHidDeviceAppSdpSettings(
                    name, "Phone gamepad", "Zephyr",
                    SUBCLASS_GAMEPAD, DESCRIPTOR,
                )
                val qos = BluetoothHidDeviceAppQosSettings(
                    BluetoothHidDeviceAppQosSettings.SERVICE_BEST_EFFORT,
                    800, 9, 0, 11250, BluetoothHidDeviceAppQosSettings.MAX,
                )
                dev.registerApp(sdp, null, qos, sdpExecutor, callback)
            }

            override fun onServiceDisconnected(profile: Int) {
                hid = null; registered = false; host = null
                emit("unavailable", null)
            }
        }, BluetoothProfile.HID_DEVICE)
    }

    /** Windows XInput path: BLE HID-over-GATT with an Xbox controller identity. */
    private fun startBle() {
        val a = adapter
        if (a == null || !a.isEnabled || !hasPermission() || ble != null) return
        hid?.let { stop() }
        ble = BleHid(activity, a, ::emit, ::rumble).also { if (!it.start()) { ble = null; emit("unavailable", null) } }
    }

    private fun stop() {
        ble?.stop(); ble = null
        hid?.let {
            it.unregisterApp()
            adapter?.closeProfileProxy(BluetoothProfile.HID_DEVICE, it)
        }
        hid = null; registered = false; host = null
        emit("unavailable", null)
    }

    private val callback = object : BluetoothHidDevice.Callback() {
        override fun onAppStatusChanged(pluggedDevice: BluetoothDevice?, isRegistered: Boolean) {
            registered = isRegistered
            emit(if (isRegistered) "ready" else "unavailable", null)
        }

        override fun onConnectionStateChanged(device: BluetoothDevice, state: Int) {
            when (state) {
                BluetoothProfile.STATE_CONNECTED -> { host = device; emit("connected", device); flush() }
                BluetoothProfile.STATE_CONNECTING -> emit("connecting", device)
                BluetoothProfile.STATE_DISCONNECTED -> {
                    if (host?.address == device.address) host = null
                    emit("disconnected", device)
                }
            }
        }

        override fun onGetReport(device: BluetoothDevice, type: Byte, id: Byte, bufferSize: Int) {
            hid?.replyReport(device, type, id, lastSent)
        }

        override fun onSetReport(device: BluetoothDevice, type: Byte, id: Byte, data: ByteArray?) {
            hid?.reportError(device, BluetoothHidDevice.ERROR_RSP_SUCCESS)
        }
    }

    // ---- low-latency sender ---------------------------------------------

    private fun submit(data: ByteArray) {
        // Only schedule a flush if none is pending; newer data replaces older.
        if (latest.getAndSet(data) == null) senderHandler.postAtFrontOfQueue(::flush)
    }

    private fun flush() {
        val data = latest.getAndSet(null) ?: return
        ble?.let { it.send(data); return }
        val dev = host ?: return
        lastSent = data
        hid?.sendReport(dev, REPORT_ID, data)
    }

    /** The phone has a single motor, so the two Xbox motors are folded into one amplitude. */
    private fun rumble(strong: Int, weak: Int, lt: Int, rt: Int, duration: Int) {
        val v = vibrator ?: return
        if (!rumbleEnabled) return
        val level = maxOf(strong, weak * 7 / 10, lt / 2, rt / 2)
        if (level <= 0) { v.cancel(); return }
        val ms = (if (duration == 0) 100 else duration * 10).coerceIn(20, 2550).toLong()
        val effect = if (v.hasAmplitudeControl())
            VibrationEffect.createOneShot(ms, (level * 255 / 100).coerceIn(1, 255))
        else VibrationEffect.createOneShot(ms, VibrationEffect.DEFAULT_AMPLITUDE)
        v.vibrate(effect)
    }

    private fun emit(state: String, device: BluetoothDevice?) {
        val payload = mapOf(
            "state" to state,
            "name" to (device?.name ?: device?.address),
            "address" to device?.address,
        )
        main.post { events?.success(payload) }
    }

    companion object {
        const val REQ_PERM = 7001
        const val REPORT_ID = 1
        const val REPORT_SIZE = 9
        const val SUBCLASS_GAMEPAD: Byte = 0x08

        private fun b(vararg v: Int) = ByteArray(v.size) { v[it].toByte() }

        /**
         * Xbox One S (Bluetooth) report layout, report ID 1, 16 bytes:
         *  0-7  LX LY RX RY (u16, centre 32768)    8-11 LT RT (10 bit)
         *  12   hat (0 = neutral, 1..8)            13-14 15 buttons (A B X Y LB RB View Menu LS RS)
         *  15   Xbox/Guide button (AC Back)
         * Windows binds its native XInput driver (xinputhid) to this layout.
         */
        val XINPUT_DESCRIPTOR = b(
            0x05, 0x01, 0x09, 0x05, 0xA1, 0x01, 0x85, 0x01,
            // left stick
            0x09, 0x01, 0xA1, 0x00, 0x09, 0x30, 0x09, 0x31, 0x15, 0x00, 0x27, 0xFF, 0xFF, 0x00, 0x00,
            0x95, 0x02, 0x75, 0x10, 0x81, 0x02, 0xC0,
            // right stick
            0x09, 0x01, 0xA1, 0x00, 0x09, 0x32, 0x09, 0x35, 0x15, 0x00, 0x27, 0xFF, 0xFF, 0x00, 0x00,
            0x95, 0x02, 0x75, 0x10, 0x81, 0x02, 0xC0,
            // left trigger (Brake), 10 bit + 6 padding
            0x05, 0x02, 0x09, 0xC5, 0x15, 0x00, 0x26, 0xFF, 0x03, 0x95, 0x01, 0x75, 0x0A, 0x81, 0x02,
            0x15, 0x00, 0x25, 0x00, 0x75, 0x06, 0x95, 0x01, 0x81, 0x03,
            // right trigger (Accelerator)
            0x05, 0x02, 0x09, 0xC4, 0x15, 0x00, 0x26, 0xFF, 0x03, 0x95, 0x01, 0x75, 0x0A, 0x81, 0x02,
            0x15, 0x00, 0x25, 0x00, 0x75, 0x06, 0x95, 0x01, 0x81, 0x03,
            // hat
            0x05, 0x01, 0x09, 0x39, 0x15, 0x01, 0x25, 0x08, 0x35, 0x00, 0x46, 0x3B, 0x01, 0x66, 0x14, 0x00,
            0x75, 0x04, 0x95, 0x01, 0x81, 0x42,
            0x75, 0x04, 0x95, 0x01, 0x15, 0x00, 0x25, 0x00, 0x35, 0x00, 0x45, 0x00, 0x65, 0x00, 0x81, 0x03,
            // 15 buttons + 1 padding
            0x05, 0x09, 0x19, 0x01, 0x29, 0x0F, 0x15, 0x00, 0x25, 0x01, 0x75, 0x01, 0x95, 0x0F, 0x81, 0x02,
            0x75, 0x01, 0x95, 0x01, 0x15, 0x00, 0x25, 0x00, 0x81, 0x03,
            // Xbox button (consumer AC Back) + 7 padding
            0x05, 0x0C, 0x0A, 0x24, 0x02, 0x15, 0x00, 0x25, 0x01, 0x95, 0x01, 0x75, 0x01, 0x81, 0x02,
            0x15, 0x00, 0x25, 0x00, 0x75, 0x07, 0x95, 0x01, 0x81, 0x03,
            // rumble output report (ID 3)
            0x05, 0x0F, 0x09, 0x21, 0x85, 0x03, 0xA1, 0x02,
            0x09, 0x97, 0x15, 0x00, 0x25, 0x01, 0x75, 0x04, 0x95, 0x01, 0x91, 0x02,
            0x15, 0x00, 0x25, 0x00, 0x75, 0x04, 0x95, 0x01, 0x91, 0x03,
            0x09, 0x70, 0x15, 0x00, 0x25, 0x64, 0x75, 0x08, 0x95, 0x04, 0x91, 0x02,
            0x09, 0x50, 0x66, 0x01, 0x10, 0x55, 0x0E, 0x15, 0x00, 0x26, 0xFF, 0x00, 0x75, 0x08, 0x95, 0x01, 0x91, 0x02,
            0x09, 0xA7, 0x15, 0x00, 0x26, 0xFF, 0x00, 0x75, 0x08, 0x95, 0x01, 0x91, 0x02,
            0x65, 0x00, 0x55, 0x00,
            0x09, 0x7C, 0x15, 0x00, 0x26, 0xFF, 0x00, 0x75, 0x08, 0x95, 0x01, 0x91, 0x02,
            0xC0,
            0xC0,
        )

        /**
         * Report ID 1, 9 bytes:
         *  0-1  16 buttons, Linux/Android gamepad order: A B - X Y - LB RB - - Back Start Guide LS RS
         *  2    hat switch (0 = neutral, 1..8 = N, NE, E, SE, S, SW, W, NW)
         *  3-6  LX LY RX RY  (signed 8 bit)
         *  7-8  LT RT        (unsigned 8 bit)
         */
        val DESCRIPTOR = byteArrayOf(
            0x05, 0x01, 0x09, 0x05, 0xA1.toByte(), 0x01,
            0x85.toByte(), 0x01,
            // buttons
            0x05, 0x09, 0x19, 0x01, 0x29, 0x10, 0x15, 0x00, 0x25, 0x01,
            0x75, 0x01, 0x95.toByte(), 0x10, 0x81.toByte(), 0x02,
            // hat
            0x05, 0x01, 0x09, 0x39, 0x15, 0x01, 0x25, 0x08,
            0x75, 0x04, 0x95.toByte(), 0x01, 0x81.toByte(), 0x42,
            0x75, 0x04, 0x95.toByte(), 0x01, 0x81.toByte(), 0x03,
            // sticks
            0x05, 0x01, 0x09, 0x30, 0x09, 0x31, 0x09, 0x32, 0x09, 0x35,
            0x15, 0x81.toByte(), 0x25, 0x7F, 0x75, 0x08, 0x95.toByte(), 0x04, 0x81.toByte(), 0x02,
            // triggers
            0x05, 0x02, 0x09, 0xC5.toByte(), 0x09, 0xC4.toByte(), 0x15, 0x00, 0x26, 0xFF.toByte(), 0x00,
            0x75, 0x08, 0x95.toByte(), 0x02, 0x81.toByte(), 0x02,
            0xC0.toByte(),
        )
    }
}




