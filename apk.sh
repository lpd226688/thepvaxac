#!/bin/bash
# Đóng gói "Thép và Xác" thành APK. GitHub tự chạy file này, không cần sửa gì.
set -euo pipefail
[ -f index.html ] || { echo "::error::Chua co file index.html trong kho. Hay tai index.html len roi chay lai."; exit 1; }
tail -c 200 index.html | grep -q '</html>' || { echo "::error::File index.html bi thieu, hay tai len lai."; exit 1; }
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/usr/local/lib/android/sdk}}"
BT="$SDK/build-tools/$(ls "$SDK/build-tools" | grep -E '^[0-9.]+$' | sort -V | tail -1)"
JAR="$SDK/platforms/$(ls "$SDK/platforms" | grep -E '^android-[0-9]+$' | sort -V | tail -1)/android.jar"
echo "Cong cu: $BT"; echo "Nen: $JAR"
N="${GITHUB_RUN_NUMBER:-1}"; REPO="${GITHUB_REPOSITORY:-x/x}"; REF="${GITHUB_REF_NAME:-main}"
W="$(mktemp -d)"; mkdir -p "$W/src/app/thepvaxac" "$W/res/mipmap-anydpi-v26" "$W/res/drawable" "$W/res/values" "$W/assets" "$W/cls" "$W/dex"
cp index.html "$W/assets/index.html"

cat > "$W/AndroidManifest.xml" <<'X'
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="app.thepvaxac">
  <uses-permission android:name="android.permission.INTERNET"/>
  <uses-feature android:glEsVersion="0x00030000" android:required="true"/>
  <application android:label="Thép và Xác" android:icon="@mipmap/ic" android:theme="@style/T" android:allowBackup="true" android:hardwareAccelerated="true" android:usesCleartextTraffic="false">
    <activity android:name=".Main" android:exported="true" android:launchMode="singleTask" android:configChanges="orientation|screenSize|smallestScreenSize|screenLayout|keyboard|keyboardHidden|navigation|uiMode|density|fontScale|locale|layoutDirection">
      <intent-filter><action android:name="android.intent.action.MAIN"/><category android:name="android.intent.category.LAUNCHER"/></intent-filter>
    </activity>
  </application>
</manifest>
X
cat > "$W/res/values/s.xml" <<'X'
<?xml version="1.0" encoding="utf-8"?>
<resources>
  <color name="bg">#140F14</color>
  <style name="T" parent="@android:style/Theme.DeviceDefault.NoActionBar">
    <item name="android:windowBackground">@color/bg</item>
  </style>
</resources>
X
cat > "$W/res/mipmap-anydpi-v26/ic.xml" <<'X'
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android"><background android:drawable="@color/bg"/><foreground android:drawable="@drawable/fg"/></adaptive-icon>
X
cat > "$W/res/drawable/fg.xml" <<'X'
<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="108dp" android:height="108dp" android:viewportWidth="108" android:viewportHeight="108">
  <path android:fillColor="#D9402F" android:pathData="M54,22 L81,32 V55 C81,70 70,81 54,87 C38,81 27,70 27,55 V32 Z"/>
  <path android:fillColor="#241B20" android:pathData="M54,28 L76,36 V55 C76,67 67,76 54,81 C41,76 32,67 32,55 V36 Z"/>
  <path android:fillColor="#F5E9D4" android:pathData="M54,37 C43,37 37,44 37,53 C37,58 39,61 43,63 V70 H65 V63 C69,61 71,58 71,53 C71,44 65,37 54,37 Z"/>
  <path android:fillColor="#241B20" android:pathData="M43,51 L51,54 L50,59 H44 Z M65,51 L57,54 L58,59 H64 Z M54,59 L56,63 H52 Z M49,65 H51 V70 H49 Z M53,65 H55 V70 H53 Z M57,65 H59 V70 H57 Z"/>
</vector>
X
cat > "$W/src/app/thepvaxac/Main.java" <<'X'
package app.thepvaxac;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.SharedPreferences;
import android.os.Bundle;
import android.view.View;
import android.view.Window;
import android.view.WindowManager;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;

public class Main extends Activity {
    // Địa chỉ cố định để điểm lưu không mất khi game đổi bản
    static final String HOST = "appassets.androidplatform.net", PAGE = "https://" + HOST + "/index.html";
    static final String SRC = "@SRC@";
    static final int VER = @VER@;
    WebView w;
    SharedPreferences sp;
    volatile boolean busy, dead;
    long last;

    File file() { return new File(getFilesDir(), "game.html"); }

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        requestWindowFeature(Window.FEATURE_NO_TITLE);
        WindowManager.LayoutParams p = getWindow().getAttributes();
        if (android.os.Build.VERSION.SDK_INT >= 28) p.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES;
        getWindow().setAttributes(p);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        sp = getSharedPreferences("app", MODE_PRIVATE);
        if (sp.getInt("ver", 0) != VER) { // vừa cài APK mới: dùng bản đi kèm
            file().delete();
            sp.edit().remove("etag").putInt("ver", VER).apply();
        }
        open();
    }

    void open() {
        w = new WebView(this);
        w.setBackgroundColor(0xFF140F14);
        w.setOverScrollMode(View.OVER_SCROLL_NEVER);
        WebSettings s = w.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setMediaPlaybackRequiresUserGesture(false);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setTextZoom(100);
        w.setWebChromeClient(new WebChromeClient());
        w.setWebViewClient(new WebViewClient() {
            @Override public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) {
                if (!HOST.equals(r.getUrl().getHost())) return null;
                if (!"/index.html".equals(r.getUrl().getPath())) return new WebResourceResponse("text/plain", "utf-8", 404, "Not Found", null, new java.io.ByteArrayInputStream(new byte[0]));
                try {
                    InputStream in = file().isFile() ? new FileInputStream(file()) : getAssets().open("index.html");
                    return new WebResourceResponse("text/html", "utf-8", in);
                } catch (IOException e) { return null; }
            }
            @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) { return !HOST.equals(r.getUrl().getHost()); }
            @Override public boolean onRenderProcessGone(WebView v, RenderProcessGoneDetail d) {
                if (v == w) { v.destroy(); w = null; if (!dead) open(); }
                return true;
            }
        });
        setContentView(w);
        full();
        w.loadUrl(PAGE);
    }

    @SuppressWarnings("deprecation") void full() {
        getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
            | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
    }

    @Override public void onWindowFocusChanged(boolean f) { super.onWindowFocusChanged(f); if (f) full(); }
    @Override protected void onPause() { if (w != null) w.onPause(); super.onPause(); }
    @Override protected void onResume() { super.onResume(); if (w != null) w.onResume(); check(); }
    @Override protected void onDestroy() { dead = true; if (w != null) { w.destroy(); w = null; } super.onDestroy(); }

    // Có mạng thì hỏi GitHub xem index.html có bản mới không
    void check() {
        if (busy || last != 0 && System.currentTimeMillis() - last < 600000) return;
        busy = true;
        new Thread(new Runnable() { public void run() {
            HttpURLConnection c = null;
            try {
                c = (HttpURLConnection) new URL(SRC).openConnection();
                c.setConnectTimeout(10000);
                c.setReadTimeout(30000);
                String tag = sp.getString("etag", null);
                if (tag != null) c.setRequestProperty("If-None-Match", tag);
                int code = c.getResponseCode();
                if (code == 200) {
                    ByteArrayOutputStream o = new ByteArrayOutputStream(1500000);
                    pipe(c.getInputStream(), o);
                    byte[] d = o.toByteArray();
                    String e = c.getHeaderField("ETag");
                    if (good(d)) {
                        if (!same(d)) {
                            File t = new File(getFilesDir(), "new.html");
                            FileOutputStream f = new FileOutputStream(t);
                            try { f.write(d); f.getFD().sync(); } finally { f.close(); }
                            if (!t.renameTo(file())) throw new IOException("rename");
                            ask();
                        }
                        if (e != null) sp.edit().putString("etag", e).apply();
                    }
                }
                if (code == 200 || code == 304) last = System.currentTimeMillis();
            } catch (Exception e) { // không có mạng: cứ chơi bản đang có
            } finally { if (c != null) c.disconnect(); busy = false; }
        } }).start();
    }

    static void pipe(InputStream in, ByteArrayOutputStream o) throws IOException {
        try { byte[] b = new byte[65536]; int n; while ((n = in.read(b)) > 0) o.write(b, 0, n); } finally { in.close(); }
    }

    // Chỉ nhận file đầy đủ, tải dở thì bỏ
    static boolean good(byte[] d) throws IOException {
        if (d.length < 300000) return false;
        String a = new String(d, 0, 200, "UTF-8"), z = new String(d, d.length - 200, 200, "UTF-8");
        return a.contains("<!DOCTYPE html>") && z.contains("</html>");
    }

    boolean same(byte[] d) throws IOException {
        ByteArrayOutputStream o = new ByteArrayOutputStream(d.length);
        pipe(file().isFile() ? new FileInputStream(file()) : getAssets().open("index.html"), o);
        return java.util.Arrays.equals(d, o.toByteArray());
    }

    void ask() {
        runOnUiThread(new Runnable() { public void run() {
            if (dead || isFinishing()) return;
            new AlertDialog.Builder(Main.this).setTitle("Có bản mới").setMessage("Đã tải xong bản mới của game. Mở luôn thì trận đang chơi sẽ quay về lần lưu gần nhất.")
                .setPositiveButton("Mở bản mới", (d, i) -> { if (w != null) w.reload(); }).setNegativeButton("Để lần sau", null).show();
        } });
    }

    @Override public void onBackPressed() {
        if (w == null) { finish(); return; }
        w.evaluateJavascript("@BACK@", new ValueCallback<String>() { public void onReceiveValue(String r) {
            if ("1".equals(r) || dead || isFinishing()) return;
            new AlertDialog.Builder(Main.this).setMessage("Thoát game?").setPositiveButton("Thoát", (d, i) -> finish()).setNegativeButton("Ở lại", null).show();
        } });
    }
}
X
BACK="(function(){try{var c=document.getElementById('cover'),p=document.getElementById('pau');if(c.hidden){p.click();return 1}var a=c.querySelectorAll('.on [data-back],.on [data-go=home]');for(var i=0;i<a.length;i++)if(a[i].offsetParent&&scr!='pause'&&scr!='end'){a[i].click();return 1}}catch(e){}return 0})()"
sed -i "s|@SRC@|https://raw.githubusercontent.com/$REPO/$REF/index.html|;s|@VER@|$N|;s|@BACK@|${BACK//&/\\&}|" "$W/src/app/thepvaxac/Main.java"
if [ "${1:-}" = src ]; then echo "$W"; exit 0; fi

"$BT/aapt2" compile --dir "$W/res" -o "$W/res.zip"
"$BT/aapt2" link -o "$W/a.apk" -I "$JAR" --manifest "$W/AndroidManifest.xml" --min-sdk-version 26 --target-sdk-version 34 --version-code "$N" --version-name "1.$N" -A "$W/assets" "$W/res.zip"
javac -encoding UTF-8 -source 8 -target 8 -Xlint:-options -classpath "$JAR" -d "$W/cls" "$W/src/app/thepvaxac/Main.java"
find "$W/cls" -name '*.class' -print0 | xargs -0 "$BT/d8" --release --lib "$JAR" --min-api 26 --output "$W/dex"
(cd "$W/dex" && zip -q "$W/a.apk" classes.dex)
"$BT/zipalign" -f 4 "$W/a.apk" "$W/b.apk"
# KEY là chữ ký riêng của chủ game. Có nó thì APK sau cài đè được lên APK trước
if [ -n "${KEY:-}" ]; then
  printf '%s' "$KEY" | tr -d ' \r\n\t' | base64 -d > "$W/k.pk8" || { echo "::error::KEY dan bi thieu hoac thua chu, hay dan lai."; exit 1; }
else
  echo "::error::Chua co KEY. Vao Settings, Secrets and variables, Actions, New repository secret, dat ten KEY."; exit 1
fi
cat > "$W/c.pem" <<'X'
-----BEGIN CERTIFICATE-----
MIIBgzCCASmgAwIBAgIUGzIrLKBCvp2YXWhsm3s8J4T95okwCgYIKoZIzj0EAwIw
FjEUMBIGA1UEAwwLVGhlcCB2YSBYYWMwIBcNMjYxMjMxMDA0NzIzWhgPMjA3NjEy
MTgwMDQ3MjNaMBYxFDASBgNVBAMMC1RoZXAgdmEgWGFjMFkwEwYHKoZIzj0CAQYI
KoZIzj0DAQcDQgAENa1x2XuYdrzm0y/co0SqrreHD+0y/6vf5N3HfAkiFejLviGN
DP6IoqRnDo2TB8+MHHoqhL137yDt2EHxQzoE1qNTMFEwHQYDVR0OBBYEFEg+ELHF
gejHbkUzJfJtzMJyKd6iMB8GA1UdIwQYMBaAFEg+ELHFgejHbkUzJfJtzMJyKd6i
MA8GA1UdEwEB/wQFMAMBAf8wCgYIKoZIzj0EAwIDSAAwRQIhAIRVSuEkq7JQifG7
vtivDvTNPbuEnCEVfLy0oUda/0JUAiB2tAH3N9vfNE3x8gv/jbdkOYWJsKkbyyhj
xGeV0HK+gw==
-----END CERTIFICATE-----
X
"$BT/apksigner" sign --key "$W/k.pk8" --cert "$W/c.pem" --out ThepVaXac.apk "$W/b.apk"
"$BT/apksigner" verify ThepVaXac.apk
rm -f "$W/k.pk8"
ls -la ThepVaXac.apk
