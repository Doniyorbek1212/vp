package com.aegisvpn.aegis_vpn

import android.content.Context
import android.util.Log
import com.wireguard.android.backend.GoBackend
import com.wireguard.android.backend.Tunnel
import com.wireguard.config.Config
import java.io.BufferedReader
import java.io.StringReader
import java.util.concurrent.Executors

/**
 * Production Android WireGuard Tunnel Manager backed by official `com.wireguard.android:tunnel` GoBackend.
 * Performs real ChaCha20-Poly1305 / Curve25519 encrypted UDP tunneling and real rx/tx byte statistics.
 */
object WireGuardManager {
    private const val TAG = "AegisWireGuard"
    private val executor = Executors.newSingleThreadExecutor()

    @Volatile
    private var backend: GoBackend? = null

    @Volatile
    var currentState: String = "disconnected"
        private set

    @Volatile
    var stateListener: ((String) -> Unit)? = null

    private val tunnel = object : Tunnel {
        override fun getName(): String = "aegiswg0"
        override fun onStateChange(newState: Tunnel.State) {
            val mapped = when (newState) {
                Tunnel.State.UP -> "connected"
                Tunnel.State.DOWN -> "disconnected"
                else -> "disconnected"
            }
            updateState(mapped)
        }
    }

    private fun ensureBackend(context: Context): GoBackend {
        return backend ?: synchronized(this) {
            backend ?: GoBackend(context.applicationContext).also { backend = it }
        }
    }

    fun connect(
        context: Context,
        wgQuickConfig: String,
        bypassedApps: List<String>,
        callback: (Boolean) -> Unit
    ) {
        updateState("connecting")
        executor.execute {
            try {
                val goBackend = ensureBackend(context)
                val parsed = Config.parse(BufferedReader(StringReader(wgQuickConfig)))

                // Inject Split Tunneling exclusions + self-package exclusion into Interface
                val ifaceBuilder = com.wireguard.config.Interface.Builder()
                    .parseAddresses(parsed.`interface`.addresses.joinToString(",") { it.toString() })
                    .parsePrivateKey(parsed.`interface`.keyPair.privateKey.toBase64())

                if (parsed.`interface`.dnsServers.isNotEmpty()) {
                    ifaceBuilder.parseDnsServers(
                        parsed.`interface`.dnsServers.joinToString(",") { it.hostAddress ?: "" }
                    )
                }
                parsed.`interface`.mtu.ifPresent { ifaceBuilder.setMtu(it) }

                val excluded = LinkedHashSet<String>()
                excluded.add(context.packageName)
                excluded.addAll(bypassedApps)
                ifaceBuilder.excludeApplications(excluded)

                val finalConfig = Config.Builder()
                    .setInterface(ifaceBuilder.build())
                    .addPeers(parsed.peers)
                    .build()

                goBackend.setState(tunnel, Tunnel.State.UP, finalConfig)
                updateState("connected")
                Log.i(TAG, "WireGuard GoBackend UP successfully")
                callback(true)
            } catch (e: Exception) {
                Log.e(TAG, "WireGuard connect failed", e)
                updateState("error")
                callback(false)
            }
        }
    }

    fun disconnect(context: Context, callback: () -> Unit) {
        updateState("disconnecting")
        executor.execute {
            try {
                ensureBackend(context).setState(tunnel, Tunnel.State.DOWN, null)
            } catch (e: Exception) {
                Log.w(TAG, "WireGuard disconnect warning", e)
            } finally {
                updateState("disconnected")
                callback()
            }
        }
    }

    fun getSessionStats(context: Context): Map<String, Long> {
        if (currentState != "connected") {
            return mapOf("rxBytes" to 0L, "txBytes" to 0L)
        }
        return try {
            val stats = ensureBackend(context).getStatistics(tunnel)
            mapOf(
                "rxBytes" to stats.totalRx(),
                "txBytes" to stats.totalTx()
            )
        } catch (_: Exception) {
            mapOf("rxBytes" to 0L, "txBytes" to 0L)
        }
    }

    private fun updateState(next: String) {
        currentState = next
        stateListener?.invoke(next)
    }
}
