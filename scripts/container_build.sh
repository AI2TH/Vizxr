#!/bin/bash
set -e

BUILD_FORMAT="${1:-apk}"
BUILD_TYPE="${2:-release}"
echo "=== Starting Vizxr container build (${BUILD_FORMAT}, ${BUILD_TYPE}) ==="

git config --global --add safe.directory /opt/flutter 2>/dev/null || true

echo "--- Step 1: Scaffold fresh workspace ---"
rm -rf /tmp/workspace
flutter create --no-pub --project-name vizxr --org com.ai2th --platforms android /tmp/workspace
cd /tmp/workspace

echo "--- Step 2: Apply Vizxr sources ---"
cp -r /src/lib/. lib/
cp /src/pubspec.yaml pubspec.yaml
cp /src/android/app/src/main/AndroidManifest.xml android/app/src/main/AndroidManifest.xml
[ -d /src/android/app/src/main/res ] && cp -r /src/android/app/src/main/res/. android/app/src/main/res/ || true
[ -d /src/android/app/src/main/kotlin ] && cp -r /src/android/app/src/main/kotlin/. android/app/src/main/kotlin/ || true
[ -d /src/assets ] && cp -r /src/assets/. assets/ || true
[ -d /src/test ] && cp -r /src/test/. test/ || true

echo "--- Step 2b: Configure Gradle 8.11.1, AGP 8.9.1, SDK 36 & release signing ---"
sed -i 's|distributionUrl=.*|distributionUrl=https\://services.gradle.org/distributions/gradle-8.11.1-bin.zip|' \
    android/gradle/wrapper/gradle-wrapper.properties

sed -i 's/id "com.android.application" version "[^"]*"/id "com.android.application" version "8.9.1"/' android/settings.gradle
sed -i 's/id "org.jetbrains.kotlin.android" version "[^"]*"/id "org.jetbrains.kotlin.android" version "2.0.0"/' android/settings.gradle

sed -i 's/compileSdk = flutter.compileSdkVersion/compileSdk = 36/' android/app/build.gradle
sed -i 's/minSdk = flutter.minSdkVersion/minSdk = 24/' android/app/build.gradle
sed -i 's/targetSdk = flutter.targetSdkVersion/targetSdk = 36/' android/app/build.gradle
sed -i 's/defaultConfig {/kotlinOptions {\n        jvmTarget = "1.8"\n    }\n\n    defaultConfig {/' android/app/build.gradle

cat >> android/gradle.properties <<'EOF'
kotlin.compiler.execution.strategy=in-process
android.builtInKotlin=false
android.newDsl=false
android.suppressUnsupportedCompileSdk=36
EOF

if [ -f /src/android/key.properties ]; then
    cp /src/android/key.properties android/key.properties
    KEYSTORE_FILE=$(grep "^storeFile=" android/key.properties | cut -d= -f2 | tr -d '\r')
    if [ -n "$KEYSTORE_FILE" ] && [ -f "/src/android/app/$KEYSTORE_FILE" ]; then
        cp "/src/android/app/$KEYSTORE_FILE" "android/app/$KEYSTORE_FILE"
        awk '
        /buildTypes \{/ {
            print "    signingConfigs {"
            print "        release {"
            print "            def kp = new Properties()"
            print "            def kf = rootProject.file(\"key.properties\")"
            print "            if (kf.exists()) { kf.withReader(\"UTF-8\") { kp.load(it) } }"
            print "            storeFile file(kp.getProperty(\"storeFile\"))"
            print "            storePassword kp.getProperty(\"storePassword\")"
            print "            keyAlias kp.getProperty(\"keyAlias\")"
            print "            keyPassword kp.getProperty(\"keyPassword\")"
            print "        }"
            print "    }"
            print ""
        }
        {
            gsub(/signingConfig = signingConfigs\.debug/, "signingConfig = signingConfigs.release")
            print
        }
        ' android/app/build.gradle > android/app/build.gradle.tmp && mv android/app/build.gradle.tmp android/app/build.gradle
        echo "Configured release signing using android/app/$KEYSTORE_FILE"
    fi
fi

printf "flutter.sdk=/opt/flutter\nsdk.dir=/opt/android-sdk\n" > android/local.properties

echo "--- Step 3: flutter pub get ---"
flutter pub get

echo "--- Step 4: Setup Gradle environment ---"
export GRADLE_USER_HOME=/tmp/.gradle
mkdir -p /tmp/.gradle
if [ -d /gradle-cache/wrapper/dists/gradle-8.11.1-bin ]; then
    echo "Pre-seeding Gradle 8.11.1 wrapper cache..."
    mkdir -p /tmp/.gradle/wrapper/dists
    cp -r /gradle-cache/wrapper/dists/gradle-8.11.1-bin /tmp/.gradle/wrapper/dists/ 2>/dev/null || true
    find /tmp/.gradle/wrapper/dists -name "*.lck" -delete 2>/dev/null || true
fi

echo "--- Step 5: flutter build ${BUILD_FORMAT} ---"
export GRADLE_OPTS="-Djava.net.preferIPv4Stack=true -Dorg.gradle.daemon=false -Dorg.gradle.vfs.watch=false -Xmx4g -Dorg.gradle.internal.http.connectionTimeout=60000 -Dorg.gradle.internal.http.socketTimeout=60000"

flutter build "${BUILD_FORMAT}" --"${BUILD_TYPE}" --no-tree-shake-icons

echo "--- Step 6: Copy artifact to output ---"
if [ "${BUILD_FORMAT}" = "appbundle" ]; then
    ART_PATH="build/app/outputs/bundle/${BUILD_TYPE}/app-${BUILD_TYPE}.aab"
    OUT_NAME="vizxr-${BUILD_TYPE}.aab"
else
    ART_PATH="build/app/outputs/flutter-apk/app-${BUILD_TYPE}.apk"
    OUT_NAME="vizxr-${BUILD_TYPE}.apk"
fi

if [ -f "$ART_PATH" ]; then
    cp "$ART_PATH" "/out/${OUT_NAME}"
    echo "Successfully built: /out/${OUT_NAME} ($(du -sh /out/${OUT_NAME} | cut -f1))"
else
    echo "ERROR: Artifact not found at $ART_PATH"
    find build/app/outputs -type f || true
    exit 1
fi
