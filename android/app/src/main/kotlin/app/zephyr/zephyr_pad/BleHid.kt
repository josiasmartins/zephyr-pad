package app.zephyr.zephyr_pad

import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattDescriptor
import android.bluetooth.BluetoothGattServer
import android.bluetooth.BluetoothGattServerCallback
import android.bluetooth.BluetoothGattService
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.bluetooth.le.AdvertiseCallback
import android.bluetooth.le.AdvertiseData
import android.bluetooth.le.AdvertiseSettings
import android.bluetooth.le.BluetoothLeAdvertiser
import android.content.Context
import android.os.Build
import android.os.ParcelUuid
import java.util.UUID

/**
 * HID over GATT (BLE) gamepad that identifies itself with an Xbox controller PnP ID,
 * so Windows binds its built-in XInput driver without any software on the PC.
 */
@SuppressLint("MissingPermission")
class BleHid(
    private val ctx: Context,
    private val adapter: BluetoothAdapter,
    private val emit: (String, BluetoothDevice?) -> Unit,
    /** strong, weak, leftTrigger, rightTrigger (0..100) and duration in 10 ms units. */
    private val onRumble: (Int, Int, Int, Int, Int) -> Unit,
) {
    private val manager = ctx.getSystemService(Context.BLUETOOTH_SERVICE) as BluetoothManager
    private var server: BluetoothGattServer? = null
    private var advertiser: BluetoothLeAdvertiser? = null
    private var inputChar: BluetoothGattCharacteristic? = null
    private var outputChar: BluetoothGattCharacteristic? = null
    private var central: BluetoothDevice? = null
    private val pendingServices = ArrayDeque<BluetoothGattService>()
    private val lock = Any()
    private var notifyOn = false
    private var inFlight = false
    private var queued: ByteArray? = null
    private var lastReport = ByteArray(16)

    private fun u(n: Int): UUID = UUID.fromString(String.format("0000%04x-0000-1000-8000-00805f9b34fb", n))
    private val perms = BluetoothGattCharacteristic.PERMISSION_READ_ENCRYPTED
    private val permsRw = perms or BluetoothGattCharacteristic.PERMISSION_WRITE_ENCRYPTED

    private val values = HashMap<UUID, ByteArray>()

    fun start(): Boolean {
        val srv = manager.openGattServer(ctx, callback) ?: return false
        server = srv

        // Device Information: PnP ID = USB-IF source, VID 0x045E, PID 0x0B13 (Xbox Wireless Controller)
        val dis = BluetoothGattService(u(0x180A), BluetoothGattService.SERVICE_TYPE_PRIMARY)
        dis.addCharacteristic(ch(u(0x2A50), BluetoothGattCharacteristic.PROPERTY_READ,
            BluetoothGattCharacteristic.PERMISSION_READ, byteArrayOf(0x02, 0x5E, 0x04, 0x13, 0x0B, 0x00, 0x05)))
        dis.addCharacteristic(ch(u(0x2A29), BluetoothGattCharacteristic.PROPERTY_READ,
            BluetoothGattCharacteristic.PERMISSION_READ, "Zephyr".toByteArray()))

        val bat = BluetoothGattService(u(0x180F), BluetoothGattService.SERVICE_TYPE_PRIMARY)
        bat.addCharacteristic(ch(u(0x2A19), BluetoothGattCharacteristic.PROPERTY_READ,
            BluetoothGattCharacteristic.PERMISSION_READ, byteArrayOf(100)))

        val hid = BluetoothGattService(u(0x1812), BluetoothGattService.SERVICE_TYPE_PRIMARY)
        hid.addCharacteristic(ch(u(0x2A4A), BluetoothGattCharacteristic.PROPERTY_READ, perms,
            byteArrayOf(0x11, 0x01, 0x00, 0x03))) // HID 1.11, normally connectable + remote wake
        hid.addCharacteristic(ch(u(0x2A4B), BluetoothGattCharacteristic.PROPERTY_READ, perms,
            HidBridge.XINPUT_DESCRIPTOR))
        hid.addCharacteristic(ch(u(0x2A4C), BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE,
            BluetoothGattCharacteristic.PERMISSION_WRITE_ENCRYPTED, byteArrayOf(0)))
        hid.addCharacteristic(ch(u(0x2A4E),
            BluetoothGattCharacteristic.PROPERTY_READ or BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE,
            permsRw, byteArrayOf(1)))
        val input = ch(u(0x2A4D),
            BluetoothGattCharacteristic.PROPERTY_READ or BluetoothGattCharacteristic.PROPERTY_NOTIFY,
            perms, ByteArray(16))
        input.addDescriptor(BluetoothGattDescriptor(u(0x2902),
            BluetoothGattDescriptor.PERMISSION_READ_ENCRYPTED or BluetoothGattDescriptor.PERMISSION_WRITE_ENCRYPTED))
        input.addDescriptor(ref(1, 1)) // report id 1, input
        inputChar = input
        hid.addCharacteristic(input)
        val output = ch(u(0x2A4D),
            BluetoothGattCharacteristic.PROPERTY_READ or BluetoothGattCharacteristic.PROPERTY_WRITE or
                BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE, permsRw, ByteArray(8))
        output.addDescriptor(ref(3, 2)) // report id 3, output (rumble)
        outputChar = output
        hid.addCharacteristic(output)

        pendingServices.addAll(listOf(dis, bat, hid))
        srv.addService(pendingServices.removeFirst())
        return true
    }

    private fun ch(uuid: UUID, props: Int, permissions: Int, value: ByteArray): BluetoothGattCharacteristic {
        val c = BluetoothGattCharacteristic(uuid, props, permissions)
        c.value = value
        return c
    }

    private fun ref(id: Int, type: Int): BluetoothGattDescriptor {
        val d = BluetoothGattDescriptor(u(0x2908), BluetoothGattDescriptor.PERMISSION_READ_ENCRYPTED)
        d.value = byteArrayOf(id.toByte(), type.toByte())
        return d
    }

    private fun advertise(name: String?) {
        val adv = adapter.bluetoothLeAdvertiser ?: return
        advertiser = adv
        val settings = AdvertiseSettings.Builder()
            .setAdvertiseMode(AdvertiseSettings.ADVERTISE_MODE_LOW_LATENCY)
            .setTxPowerLevel(AdvertiseSettings.ADVERTISE_TX_POWER_HIGH)
            .setConnectable(true).setTimeout(0).build()
        val data = AdvertiseData.Builder().setIncludeDeviceName(false)
            .addServiceUuid(ParcelUuid(u(0x1812))).build()
        val scan = AdvertiseData.Builder().setIncludeDeviceName(true).build()
        adv.startAdvertising(settings, data, scan, advCallback)
    }

    private val advCallback = object : AdvertiseCallback() {
        override fun onStartSuccess(settingsInEffect: AdvertiseSettings?) { emit("ready", null) }
        override fun onStartFailure(errorCode: Int) {
            android.util.Log.e("ZephyrPad", "BLE advertise failed: $errorCode")
            emit("unavailable", null)
        }
    }

    private val callback = object : BluetoothGattServerCallback() {
        override fun onServiceAdded(status: Int, service: BluetoothGattService) {
            val next = pendingServices.removeFirstOrNull()
            if (next != null) server?.addService(next) else advertise(null)
        }

        override fun onConnectionStateChange(device: BluetoothDevice, status: Int, newState: Int) {
            if (newState == BluetoothProfile.STATE_CONNECTED) {
                central = device
                emit("connecting", device)
            } else if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                synchronized(lock) { notifyOn = false; inFlight = false; queued = null }
                if (central?.address == device.address) central = null
                emit("disconnected", device)
                advertise(null) // allow the host to reconnect
            }
        }

        override fun onCharacteristicReadRequest(
            device: BluetoothDevice, requestId: Int, offset: Int, c: BluetoothGattCharacteristic,
        ) {
            val v = if (c === inputChar) lastReport else (c.value ?: ByteArray(0))
            val slice = if (offset <= v.size) v.copyOfRange(offset, v.size) else ByteArray(0)
            server?.sendResponse(device, requestId, BluetoothGatt.GATT_SUCCESS, offset, slice)
        }

        override fun onDescriptorReadRequest(
            device: BluetoothDevice, requestId: Int, offset: Int, d: BluetoothGattDescriptor,
        ) {
            val v = d.value ?: byteArrayOf(0, 0)
            val slice = if (offset <= v.size) v.copyOfRange(offset, v.size) else ByteArray(0)
            server?.sendResponse(device, requestId, BluetoothGatt.GATT_SUCCESS, offset, slice)
        }

        override fun onDescriptorWriteRequest(
            device: BluetoothDevice, requestId: Int, d: BluetoothGattDescriptor,
            preparedWrite: Boolean, responseNeeded: Boolean, offset: Int, value: ByteArray,
        ) {
            if (d.uuid == u(0x2902) && d.characteristic === inputChar) {
                val on = value.isNotEmpty() && (value[0].toInt() and 1) == 1
                synchronized(lock) { notifyOn = on }
                if (on) emit("connected", device)
            }
            d.value = value
            if (responseNeeded) server?.sendResponse(device, requestId, BluetoothGatt.GATT_SUCCESS, offset, value)
        }

        override fun onCharacteristicWriteRequest(
            device: BluetoothDevice, requestId: Int, c: BluetoothGattCharacteristic,
            preparedWrite: Boolean, responseNeeded: Boolean, offset: Int, value: ByteArray,
        ) {
            if (c === outputChar) parseRumble(value)
            // Protocol mode and control point writes are accepted and ignored.
            if (responseNeeded) server?.sendResponse(device, requestId, BluetoothGatt.GATT_SUCCESS, offset, value)
        }

        override fun onNotificationSent(device: BluetoothDevice, status: Int) {
            synchronized(lock) {
                inFlight = false
                queued?.let { queued = null; push(it) }
            }
        }
    }

    /**
     * Xbox rumble output report (ID 3): enable, left trigger, right trigger, strong, weak,
     * duration (10 ms), start delay, loop count.
     */
    private fun parseRumble(raw: ByteArray) {
        val v = if (raw.size >= 9 && raw[0].toInt() == 3) raw.copyOfRange(1, raw.size) else raw
        if (v.size < 6) return
        fun m(i: Int) = (v[i].toInt() and 0xFF).coerceIn(0, 100)
        onRumble(m(3), m(4), m(1), m(2), v[5].toInt() and 0xFF)
    }

    /** Latest-wins: while a notification is in flight only the newest report is kept. */
    fun send(data: ByteArray) {
        synchronized(lock) {
            lastReport = data
            if (!notifyOn || central == null) return
            if (inFlight) { queued = data; return }
            push(data)
        }
    }

    private fun push(data: ByteArray) {
        val c = inputChar ?: return
        val dev = central ?: return
        val s = server ?: return
        inFlight = true
        val ok = if (Build.VERSION.SDK_INT >= 33) {
            s.notifyCharacteristicChanged(dev, c, false, data) == BluetoothGatt.GATT_SUCCESS
        } else {
            @Suppress("DEPRECATION")
            run { c.value = data; s.notifyCharacteristicChanged(dev, c, false) }
        }
        if (!ok) inFlight = false
    }

    fun disconnect() { central?.let { server?.cancelConnection(it) } }

    fun stop() {
        runCatching { advertiser?.stopAdvertising(advCallback) }
        runCatching { central?.let { server?.cancelConnection(it) } }
        runCatching { server?.close() }
        server = null; advertiser = null; central = null; inputChar = null; outputChar = null
        synchronized(lock) { notifyOn = false; inFlight = false; queued = null }
        pendingServices.clear()
    }
}
