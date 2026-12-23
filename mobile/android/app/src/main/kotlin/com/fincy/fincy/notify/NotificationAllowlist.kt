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
        "com.snapwork.hdfc", // HDFC Bank (old app, off Play since; still on phones)
        "com.sbi.lotusintouch", // SBI YONO
        "com.csam.icici.bank.imobile", // ICICI iMobile
        "com.axis.mobile", // Axis Bank
        "com.msf.kbank.mobile", // Kotak 811
        "com.kotak.bank.mobile", // Kotak Mobile Banking
        "com.hdfcbank.android.now", // HDFC Bank
        "com.kotak811mobilebankingapp.instantsavingsupiscanandpayrecharge", // Kotak 811
        "com.Version1", // PNB ONE
        "com.bankofbaroda.bobworlddmb", // bob World
        "com.canarabank.mobility", // Canara ai1
        "com.infrasoft.uboi", // Union ease
        "com.iexceed.ib.digitalbankingprod", // IndSMART
        "com.boi.ua.android", // BOI Mobile
        "com.centralbank.retail.omni", // Cent eeZ
        "com.idfcfirstbank.optimus", // IDFC FIRST Bank
        "in.irisbyyes.app", // IRIS by YES BANK
        "com.indusind.indie", // IndusInd Bank
        "com.ausmallfinancebank.amb", // AU 0101
        "com.fedmobile", // FedMobile
        "com.snapwork.IDBI", // IDBI GO Mobile+
        "com.rblbank.mobank", // RBL MyBank
        "com.rbl.rblmycard", // RBL MyCard
        "com.bandhan.mBandhanN", // mBandhan 2.0
        "com.bandhan.mBandhan", // mBandhan
        "com.ge.capital.konysbiapp", // SBI Card
        "com.americanexpress.android.acctsvcs.in", // Amex India
        "com.creditcard.onecard", // OneCard
        "com.bob.fe", // BOBCARD
        "in.hsbc.hsbcindia", // HSBC India
        "air.app.scb.breeze.android.main.in.prod", // SC Mobile India
        "com.SIBMobile", // SIB Mirror+
        "com.cub.plus.gui", // CUB All in one
        "com.lcode.kblmbank", // KBL Mobile Plus
        "com.kvb.mobilebanking", // KVB DLite
        "com.tmb.mbank", // TMB MBank
        "com.dhanlaxmi.dhansmart.mtc", // Dhanlaxmi Bank
        "com.csbbank.csbmobile", // CSBMobile+
        "com.dcb", // DCB Bank
        "com.dbs.in.digitalbank", // digibank by DBS
        "com.lcode.ucomobilebanking", // UCO mBanking Plus
        "com.iob.iobconnect", // IOB Connect
        "com.bom.lifestylebanking", // Zen Lyfe
        "com.psb.omniretail", // PSB UnIC
        "com.lcode.jkbmpay", // JKB mPay Delight+
        "com.equitas.elevate", // Equitas 2.0
        "com.ujjivanbank.mobilebankingApk", // Ujjivan EZY
        "com.janabank.mtc", // Jana Bank
        "com.suryoday.MB", // Suryoday Mobile Banking
        "com.utkarsh.mb", // U-One by Utkarsh
        "com.gbs.esafsuper", // ESAF SUPER
        "com.saraswat.mobilebankingv2", // Saraswat Bank Mobile Banking
        "com.saraswatbank.retailbanking", // Saraswat Bank GOMO NxT
        "com.svc.mobilenxt", // SVC NXT
        "com.svcmobile.main", // SVC Mobile
        "com.iexceed.appzillon.ippbMB", // IPPB Mobile Banking
        "com.finopaymentbank.mobile", // FinoPay
        "com.nsdlpb.jiffy", // NSDL Jiffy
        "com.keralabank.oneretail", // KB Prime
        "com.sbi.upi", // BHIM SBI Pay
        "com.bankofbaroda.upi", // bob e Pay
        "com.mgs.pnbupi", // BHIM PNB
        "com.hdfcbank.payzapp", // PayZapp
        "com.naviapp", // Navi
        "money.super.payments", // super.money
        "money.jupiter", // Jupiter
        "com.mobikwik_new", // MobiKwik app
        "com.freecharge.android", // Freecharge
        "in.gokiwi.kiwitpap", // Kiwi
        "com.popclub.android", // POP UPI
        "com.myairtelapp", // Airtel app
        "in.jfs.jiofinance", // JioFinance
    )

    fun allows(packageName: String?): Boolean = packageName != null && packageName in packages
}
