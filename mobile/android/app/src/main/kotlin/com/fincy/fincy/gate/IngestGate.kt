package com.fincy.fincy.gate

import java.util.regex.Pattern
import java.util.regex.PatternSyntaxException

/**
 * Cheap pre-filter: admits only bank (alphanumeric) senders whose body has a
 * rupee amount and is not a credential (OTP) message. It mirrors the Dart
 * `GatePolicy`: the rules come from the Dart bundle through [apply], and every
 * pattern is matched case-insensitively with dot-matches-all and Unicode classes, anywhere in the
 * text (`find`, not `matches`).
 *
 * Fails closed: until a valid policy is applied it admits nothing. It holds no
 * message text and has no logging.
 */
class IngestGate {
    private class Policy(
        val sender: Pattern,
        val currency: Pattern,
        val credentials: List<Pattern>,
    )

    @Volatile
    private var policy: Policy? = null

    /**
     * Replaces the policy. An invalid pattern throws [IllegalArgumentException]
     * and leaves the gate closed, never half-open.
     */
    fun apply(senderPattern: String, currencyPattern: String, credentialPatterns: List<String>) {
        policy = null
        policy = try {
            Policy(
                compile(senderPattern),
                compile(currencyPattern),
                credentialPatterns.map(::compile),
            )
        } catch (e: PatternSyntaxException) {
            // The message would echo the pattern, which is config, not text.
            throw IllegalArgumentException("gate pattern does not compile", e)
        }
    }

    /** True once a valid policy is applied; a read before that must fail, not look empty. */
    val isReady: Boolean get() = policy != null

    /**
     * True when a message from [sender] is worth reading. Callers must check
     * this before touching the body: phone-number senders never pass.
     */
    fun admitsSender(sender: String?): Boolean {
        val p = policy ?: return false
        if (sender.isNullOrEmpty()) return false
        // Alphanumeric senders only: a sender with no letter is a phone number.
        if (sender.none { it.isLetter() }) return false
        return p.sender.matcher(sender).find()
    }

    /** True when [body] has a currency token and matches no credential shape. */
    fun admitsBody(body: String): Boolean {
        val p = policy ?: return false
        if (!p.currency.matcher(body).find()) return false
        return p.credentials.none { it.matcher(body).find() }
    }

    fun admits(sender: String?, body: String): Boolean = admitsSender(sender) && admitsBody(body)

    private fun compile(pattern: String): Pattern {
        val flags = Pattern.CASE_INSENSITIVE or Pattern.DOTALL
        // UNICODE_CHARACTER_CLASS: Dart's `\s` and `\d` are Unicode, the JVM's are ASCII by
        // default. Android's regex (ICU) is already Unicode and rejects the flag with an
        // IllegalArgumentException, so on a device the pattern compiles without it.
        return try {
            Pattern.compile(pattern, flags or Pattern.UNICODE_CHARACTER_CLASS)
        } catch (e: PatternSyntaxException) {
            throw e
        } catch (e: IllegalArgumentException) {
            Pattern.compile(pattern, flags)
        }
    }
}
