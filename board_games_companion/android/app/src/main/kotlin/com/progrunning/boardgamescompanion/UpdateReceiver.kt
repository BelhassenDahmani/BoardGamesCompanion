package com.progrunning.boardgamescompanion

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.os.Build
import java.io.File

/** Installs an update of the app, and tells the user when the new version is there. */
class UpdateReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_STATUS -> onStatus(context, intent)
            Intent.ACTION_MY_PACKAGE_REPLACED -> onUpdated(context)
        }
    }

    private fun onStatus(context: Context, intent: Intent) {
        val status = intent.getIntExtra(
            PackageInstaller.EXTRA_STATUS,
            PackageInstaller.STATUS_FAILURE,
        )
        if (status == PackageInstaller.STATUS_SUCCESS) {
            return
        }
        if (status == PackageInstaller.STATUS_PENDING_USER_ACTION) {
            @Suppress("DEPRECATION")
            val question = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
            if (question != null) {
                context.startActivity(question.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                return
            }
        }
        preferences(context).edit().remove(KEY_IS_UPDATING).apply()
        onFailed?.invoke(status == PackageInstaller.STATUS_FAILURE_ABORTED)
    }

    /** Android has closed the app, and it may not open itself again. */
    private fun onUpdated(context: Context) {
        val preferences = preferences(context)
        if (!preferences.getBoolean(KEY_IS_UPDATING, false)) {
            return
        }
        preferences.edit().remove(KEY_IS_UPDATING).apply()

        val language = File(context.getDir("flutter", Context.MODE_PRIVATE), "language.txt")
        val isFrench = language.exists() && language.readText().trim() == "french"
        val version = context.packageManager.getPackageInfo(context.packageName, 0).versionName
        val manager = context.getSystemService(NotificationManager::class.java)
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL,
                    if (isFrench) "Mises à jour de l'app" else "Updates of the app",
                    NotificationManager.IMPORTANCE_HIGH,
                ),
            )
            Notification.Builder(context, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        manager.notify(
            NOTIFICATION_ID,
            builder
                .setSmallIcon(R.drawable.ic_notification)
                .setColor(COLOR)
                .setContentTitle("TN Dice Companion $version")
                .setContentText(
                    if (isFrench) "Mise à jour terminée. Touche ici pour voir les nouveautés."
                    else "The update is done. Tap to see what's new.",
                )
                .setAutoCancel(true)
                .setContentIntent(
                    PendingIntent.getActivity(
                        context,
                        0,
                        context.packageManager.getLaunchIntentForPackage(context.packageName),
                        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                    ),
                )
                .build(),
        )
    }

    companion object {
        private const val ACTION_STATUS = "com.belhassen.boardgamescompanion.UPDATE_STATUS"
        private const val KEY_IS_UPDATING = "isUpdating"

        /** The same channel as the news about updates in Dart. */
        private const val CHANNEL = "app"
        private const val NOTIFICATION_ID = 1
        private const val COLOR = 0xFFD8B25E.toInt()

        /** Called with whether it was the user who has cancelled. */
        var onFailed: ((Boolean) -> Unit)? = null

        private fun preferences(context: Context) =
            context.getSharedPreferences("update", Context.MODE_PRIVATE)

        /** Takes a moment, so it doesn't belong on the main thread. */
        fun install(context: Context, file: File) {
            val installer = context.packageManager.packageInstaller
            val params = PackageInstaller.SessionParams(
                PackageInstaller.SessionParams.MODE_FULL_INSTALL,
            )
            params.setAppPackageName(context.packageName)
            params.setSize(file.length())
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                // The user has just agreed in the app. Android may still ask, and checks the key
                params.setRequireUserAction(
                    PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED,
                )
            }
            val id = installer.createSession(params)
            installer.openSession(id).use { session ->
                session.openWrite("update", 0, file.length()).use { output ->
                    file.inputStream().use { it.copyTo(output) }
                    session.fsync(output)
                }
                // This process may be gone before the answer
                preferences(context).edit().putBoolean(KEY_IS_UPDATING, true).commit()
                val mutable =
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE
                    else 0
                session.commit(
                    PendingIntent.getBroadcast(
                        context,
                        id,
                        Intent(context, UpdateReceiver::class.java).setAction(ACTION_STATUS),
                        PendingIntent.FLAG_UPDATE_CURRENT or mutable,
                    ).intentSender,
                )
            }
        }
    }
}
