package com.fincy.fincy

import java.io.File
import org.json.JSONArray
import org.json.JSONObject

/** The gate policy values from the real parser bundle, for parity with Dart. */
object TestBundle {
    // Gradle runs unit tests with the module directory (android/app) as cwd.
    private val assets = File("../../assets/parser")

    class Policy(
        val senderPattern: String,
        val currencyPattern: String,
        val credentialPatterns: List<String>,
    )

    fun policy(): Policy {
        val bundle = JSONObject(File(assets, "bundle.json").readText())
        val classifier = bundle.getJSONObject("classifier")
        val otp = classifier.getJSONArray("otp")
        return Policy(
            senderPattern = classifier.getString("bankSender"),
            currencyPattern = bundle.getJSONObject("gate").getString("currency"),
            credentialPatterns = (0 until otp.length()).map { otp.getString(it) },
        )
    }

    class Fixture(val name: String, val sender: String, val body: String, val admit: Boolean)

    fun fixtures(): List<Fixture> {
        val array = JSONArray(File(assets, "gate_fixtures.json").readText())
        return (0 until array.length()).map {
            val o = array.getJSONObject(it)
            Fixture(o.getString("name"), o.getString("sender"), o.getString("body"), o.getBoolean("admit"))
        }
    }
}
