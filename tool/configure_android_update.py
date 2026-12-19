from pathlib import Path
import re


android = Path("android")
manifest = android / "app" / "src" / "main" / "AndroidManifest.xml"
if not manifest.exists():
    raise SystemExit("AndroidManifest.xml not found; run flutter create first")

text = manifest.read_text(encoding="utf-8")
text = text.replace('android:label="word_notes"', 'android:label="我的词本"', 1)
permission = '<uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES" />'
if "android.permission.REQUEST_INSTALL_PACKAGES" not in text:
    text = text.replace(
        '<manifest xmlns:android="http://schemas.android.com/apk/res/android">',
        '<manifest xmlns:android="http://schemas.android.com/apk/res/android">\n'
        f"    {permission}",
        1,
    )

provider = '''        <provider
            android:name="androidx.core.content.FileProvider"
            android:authorities="${applicationId}.fileprovider"
            android:exported="false"
            android:grantUriPermissions="true">
            <meta-data
                android:name="android.support.FILE_PROVIDER_PATHS"
                android:resource="@xml/file_paths" />
        </provider>
'''
if "androidx.core.content.FileProvider" not in text:
    text = text.replace("    </application>", provider + "    </application>", 1)
manifest.write_text(text, encoding="utf-8")

xml_dir = android / "app" / "src" / "main" / "res" / "xml"
xml_dir.mkdir(parents=True, exist_ok=True)
(xml_dir / "file_paths.xml").write_text(
    '''<?xml version="1.0" encoding="utf-8"?>
<paths xmlns:android="http://schemas.android.com/apk/res/android">
    <cache-path name="updates" path="updates/" />
</paths>
''',
    encoding="utf-8",
)

activities = list((android / "app" / "src" / "main" / "kotlin").rglob("MainActivity.kt"))
if len(activities) != 1:
    raise SystemExit(f"Expected one MainActivity.kt, found {len(activities)}")
activity = activities[0]
source = activity.read_text(encoding="utf-8")
match = re.search(r"^package\s+([\w.]+)", source, re.MULTILINE)
if not match:
    raise SystemExit("Could not detect MainActivity package")
package = match.group(1)
activity.write_text(
    f'''package {package}

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {{
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {{
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "word_notes/update")
            .setMethodCallHandler {{ call, result ->
                when (call.method) {{
                    "canInstallPackage" -> {{
                        val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {{
                            packageManager.canRequestPackageInstalls()
                        }} else {{
                            true
                        }}
                        result.success(allowed)
                    }}

                    "openInstallPermissionSettings" -> {{
                        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {{
                            Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            )
                        }} else {{
                            Intent(Settings.ACTION_SECURITY_SETTINGS)
                        }}
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(null)
                    }}

                    "installApk" -> {{
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {{
                            result.error("invalid_path", "APK path is required", null)
                            return@setMethodCallHandler
                        }}
                        val file = File(path)
                        if (!file.exists()) {{
                            result.error("file_missing", "APK file does not exist", null)
                            return@setMethodCallHandler
                        }}
                        try {{
                            val uri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                file
                            )
                            val intent = Intent(Intent.ACTION_VIEW).apply {{
                                setDataAndType(uri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }}
                            startActivity(intent)
                            result.success(true)
                        }} catch (error: Exception) {{
                            result.error("install_failed", error.message, null)
                        }}
                    }}

                    else -> result.notImplemented()
                }}
            }}
    }}
}}
''',
    encoding="utf-8",
)

print("android_update_config_ok")
