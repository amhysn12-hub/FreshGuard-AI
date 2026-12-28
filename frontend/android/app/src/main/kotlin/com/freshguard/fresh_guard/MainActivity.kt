package com.freshguard.fresh_guard

import io.flutter.embedding.android.FlutterActivity

import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.net.Inet4Address
import java.net.NetworkInterface
import android.net.ConnectivityManager
import android.net.NetworkCapabilities

class MainActivity : FlutterActivity() {
    private val handler = Handler(Looper.getMainLooper())
    private var cancelSearch: (() -> Unit)? = null

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "freshguard/lan").setMethodCallHandler { call, reply ->
            when (call.method) {
                "emulator" -> reply.success(Build.HARDWARE in listOf("ranchu","goldfish") ||
                    Build.PRODUCT.startsWith("sdk_gphone"))
                "search" -> search(reply)
                "wifiPrefixes" -> reply.success(wifiPrefixes())
                else -> reply.notImplemented()
            }
        }
    }

    // The hotspot owner may have cellular as its default network. Include its
    // physical AP interface as well as Wi-Fi links reported by Android.
    @Suppress("DEPRECATION")
    private fun wifiPrefixes(): List<String> {
        val cm = getSystemService(CONNECTIVITY_SERVICE) as ConnectivityManager
        val names = runCatching {
            cm.allNetworks.mapNotNull { n ->
                val caps = cm.getNetworkCapabilities(n) ?: return@mapNotNull null
                if (caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) &&
                    !caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN))
                    cm.getLinkProperties(n)?.interfaceName else null
            }
        }.getOrDefault(emptyList())
        return runCatching {
            NetworkInterface.getNetworkInterfaces().toList().filter {
                it.isUp && !it.isLoopback && (it.name in names ||
                    it.name.matches(Regex("(wlan|ap|softap|swlan|wifi|bridge|ap_br|br|sap)[0-9]+")))
            }.flatMap { nic ->
                nic.interfaceAddresses.filter { it.address is Inet4Address }
                    .map { "${it.address.hostAddress}/${it.networkPrefixLength}" }
            }
        }.getOrDefault(emptyList())
    }

    @Suppress("DEPRECATION")
    private fun search(reply: MethodChannel.Result) {
        cancelSearch?.invoke()
        val nsd = getSystemService(NSD_SERVICE) as NsdManager
        lateinit var listener: NsdManager.DiscoveryListener
        var done = false
        fun finish(ip: String?) {
            handler.post {
                if (!done) {
                    done = true
                    runCatching { nsd.stopServiceDiscovery(listener) }
                    reply.success(ip)
                }
            }
        }
        listener = object: NsdManager.DiscoveryListener {
            override fun onDiscoveryStarted(type: String) {}
            override fun onDiscoveryStopped(type: String) {}
            override fun onStartDiscoveryFailed(type: String, error: Int) = finish(null)
            override fun onStopDiscoveryFailed(type: String, error: Int) {}
            override fun onServiceLost(info: NsdServiceInfo) {}
            override fun onServiceFound(info: NsdServiceInfo) {
                if (info.serviceName != "FreshGuard") return
                runCatching {
                    nsd.resolveService(info, object: NsdManager.ResolveListener {
                        override fun onResolveFailed(info: NsdServiceInfo, error: Int) {}
                        override fun onServiceResolved(info: NsdServiceInfo) {
                            if (info.port == 8443 && info.host is Inet4Address) finish(info.host?.hostAddress)
                        }
                    })
                }
            }
        }
        cancelSearch = { finish(null) }
        handler.postDelayed({ finish(null) }, 4000)
        runCatching { nsd.discoverServices("_freshguard._tcp.", NsdManager.PROTOCOL_DNS_SD, listener) }
            .onFailure { finish(null) }
    }

    override fun onDestroy() {
        cancelSearch?.invoke()
        super.onDestroy()
    }
}
