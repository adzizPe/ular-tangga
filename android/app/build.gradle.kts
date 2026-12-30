import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

fun propertiesFrom(name: String) = Properties().apply {
    val file = rootProject.file(name)
    if (file.isFile) file.inputStream().use { load(it) }
}
val keys = propertiesFrom("key.properties")
val testing = providers.environmentVariable("ULAR_TANGGA_PLAY_TESTING").orNull == "true"
val production = propertiesFrom("release.properties")
val qa = propertiesFrom("testing.properties")
val testApp = "ca-app-pub-3940256099942544~3347511713"
// UMP memerlukan ID aplikasi milik studio. Ketiga unit QA tetap contoh Google.
val appId = production.getProperty("appId", "")
val banner = if (testing) "ca-app-pub-3940256099942544/9214589741" else production.getProperty("banner", "")
val interstitial = if (testing) "ca-app-pub-3940256099942544/1033173712" else production.getProperty("interstitial", "")
val rewarded = if (testing) "ca-app-pub-3940256099942544/5224354917" else production.getProperty("rewarded", "")
val endpoint = if (testing) qa.getProperty("origin","") else production.getProperty("origin", "")
val offline = production.getProperty("gameMode") == "offline"
// Gradle langsung tidak selalu menerima flutter.versionName dari Flutter CLI.
val pubspecVersion = rootProject.file("../pubspec.yaml").readLines()
    .single { it.startsWith("version:") }.substringAfter(':').trim().split('+')
val verifyRelease by tasks.registering {
    doLast {
        if (testing) {
            require(appId.matches(Regex("ca-app-pub-[0-9]{16}~[0-9]{10}"))) { "ID aplikasi UMP belum siap." }
            require(endpoint.isEmpty() || endpoint.matches(Regex("https://[A-Za-z0-9.-]+(:[0-9]+)?"))) { "Origin HTTPS pengujian tidak valid." }
            require(qa.getProperty("rightsConfirmedForTesting") == "true") { "Periksa izin aset pengujian." }
        } else {
            val publisher = appId.substringBefore("~")
            require(appId.matches(Regex("ca-app-pub-[0-9]{16}~[0-9]{10}")) && publisher != testApp.substringBefore("~") &&
                setOf(banner, interstitial, rewarded).size == 3 && listOf(banner, interstitial, rewarded).all {
                    it.matches(Regex("$publisher/[0-9]{10}"))
                }) { "Isi empat ID AdMob produksi aplikasi ini." }
            require(listOf("rightsConfirmed", "audienceReviewed", "unitsVerified").all { production.getProperty(it)=="true" })
                { "Verifikasi hak aset, audiens, privasi dan unit produksi." }
            if (offline) {
                require(endpoint.isEmpty()) { "Kosongkan origin untuk permainan lokal." }
            } else {
                require(endpoint.matches(Regex("https://[A-Za-z0-9.-]+(:[0-9]+)?"))) { "Origin HTTPS produksi belum siap." }
            }
        }
        require(listOf("storeFile","storePassword","keyAlias","keyPassword").all { !keys.getProperty(it).isNullOrBlank() } &&
            rootProject.file(keys.getProperty("storeFile")).isFile &&
            !keys.getProperty("storeFile").endsWith("debug.keystore",true) &&
            !keys.getProperty("keyAlias").equals("androiddebugkey",true)) { "Siapkan signing khusus Ular Tangga." }
    }
}
tasks.matching { it.name == "preReleaseBuild" }.configureEach { dependsOn(verifyRelease) }

android {
    namespace = "com.games.ulartangga"
    buildFeatures { buildConfig = true }
    if (testing) {
        val profile = if (endpoint.isEmpty()) "testing" else "testingOnline"
        sourceSets.getByName("release").manifest.srcFile("src/$profile/AndroidManifest.xml")
    } else if (offline) {
        sourceSets.getByName("release").manifest.srcFile("src/offline/AndroidManifest.xml")
    }
    androidResources { noCompress += listOf("mp3", "wav") }
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.games.ulartangga"
        minSdk = 24
        manifestPlaceholders["adMobAppId"] = testApp
        for (name in listOf("BANNER", "INTERSTITIAL", "ORIGIN", "REWARDED")) buildConfigField("String", name, "\"\"")
        targetSdk = flutter.targetSdkVersion
        versionCode = pubspecVersion[1].toInt()
        versionName = pubspecVersion[0]
    }

    signingConfigs {
        create("production") {
            keys.getProperty("storeFile")?.takeIf { it.isNotBlank() }?.let { storeFile = rootProject.file(it) }
            storePassword = keys.getProperty("storePassword")
            keyAlias = keys.getProperty("keyAlias")
            keyPassword = keys.getProperty("keyPassword")
        }
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("production")
            manifestPlaceholders["adMobAppId"] = appId
            buildConfigField("String","BANNER","\"$banner\"")
            buildConfigField("String","INTERSTITIAL","\"$interstitial\"")
            buildConfigField("String","REWARDED","\"$rewarded\"")
            buildConfigField("String","ORIGIN","\"$endpoint\"")
        }
    }
}

dependencies {
    implementation("com.google.android.play:app-update:2.1.0")
    testImplementation("junit:junit:4.13.2")
}

flutter {
    source = "../.."
}
