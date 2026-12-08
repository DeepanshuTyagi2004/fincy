package com.fincy.fincy.notify

/**
 * The only apps whose notifications are read: payment and bank apps. It must
 * match `notificationApps` in `assets/parser/bundle.json` (a unit test checks
 * both lists). It never holds an SMS or messaging app: SMS stays behind the
 * READ_SMS disclosure (GOOGLE_PLAY_COMPLIANCE.md section 3).
 */
object NotificationAllowlist {
    val packages: Set<String> = setOf(
        "com.google.android.apps.nbu.paisa.user", // Google Pay
        "com.phonepe.app", // PhonePe
        "net.one97.paytm", // Paytm
        "in.org.npci.upiapp", // BHIM
        "com.dreamplug.androidapp", // CRED
        "in.amazon.mShop.android.shopping", // Amazon
        "indwin.c3.shareapp", // slice
        "com.snapwork.hdfc", // HDFC Bank
        "com.sbi.lotusintouch", // SBI YONO
        "com.csam.icici.bank.imobile", // ICICI iMobile
        "com.axis.mobile", // Axis Bank
        "com.msf.kbank.mobile", // Kotak 811
        "com.kotak.bank.mobile", // Kotak Mobile Banking
    )

    fun allows(packageName: String?): Boolean = packageName != null && packageName in packages
}
