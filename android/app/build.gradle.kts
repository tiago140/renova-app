import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Chave fixa de assinatura (Tiago, 30/11/2026). Sem ela cada build saía com uma chave "debug" diferente e o Android
// recusava instalar a versão nova por cima da antiga (o vistoriador tinha de desinstalar e perdia o que não enviou).
// O arquivo android/key.properties é escrito pelo GitHub Actions a partir dos segredos ANDROID_KEYSTORE_*; ele e o
// .jks nunca entram no repositório (.gitignore). Sem o arquivo, o build continua saindo com a chave debug.
val chaveProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}
val temChaveFixa = !chaveProps.getProperty("storeFile").isNullOrBlank()

android {
    namespace = "br.com.renovavistoria.renova_vistoria"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications precisa do desugaring (APIs de data/hora do Java 8+).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "br.com.renovavistoria.renova_vistoria"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // APK de teste (01/01/2027): RENOVA_TESTE=1 sai com outro pacote e outro nome, instala AO LADO do app da
        // equipe, sem desinstalar nada. Os dados de um não aparecem no outro.
        val teste = System.getenv("RENOVA_TESTE") == "1"
        if (teste) applicationIdSuffix = ".teste"
        manifestPlaceholders["nomeApp"] = if (teste) "Renova TESTE" else "Renova Vistoria"
    }

    signingConfigs {
        if (temChaveFixa) {
            create("release") {
                storeFile = file(chaveProps.getProperty("storeFile"))
                storePassword = chaveProps.getProperty("storePassword")
                keyAlias = chaveProps.getProperty("keyAlias")
                keyPassword = chaveProps.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (temChaveFixa) "release" else "debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // Atualização pela Play Store de dentro do app (22/12/2026).
    implementation("com.google.android.play:app-update:2.1.0")
}
