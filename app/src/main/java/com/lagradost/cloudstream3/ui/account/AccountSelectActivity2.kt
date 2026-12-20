package com.lagradost.cloudstream3.ui.account

import android.annotation.SuppressLint
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import android.util.Log
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import androidx.activity.compose.setContent
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.fragment.app.FragmentActivity
import androidx.lifecycle.viewmodel.compose.viewModel
import com.lagradost.cloudstream3.CommonActivity
import com.lagradost.cloudstream3.CommonActivity.loadThemes
import com.lagradost.cloudstream3.MainActivity
import com.lagradost.cloudstream3.R
import com.lagradost.cloudstream3.scene.SceneFlutterActivity
import com.lagradost.cloudstream3.ui.settings.Globals.PHONE
import com.lagradost.cloudstream3.ui.settings.Globals.isLayout
import com.lagradost.cloudstream3.utils.BiometricAuthenticator
import com.lagradost.cloudstream3.utils.BiometricAuthenticator.BiometricCallback
import com.lagradost.cloudstream3.utils.BiometricAuthenticator.biometricPrompt
import com.lagradost.cloudstream3.utils.BiometricAuthenticator.deviceHasPasswordPinLock
import com.lagradost.cloudstream3.utils.BiometricAuthenticator.promptInfo
import com.lagradost.cloudstream3.utils.BiometricAuthenticator.startBiometricAuthentication
import com.lagradost.cloudstream3.utils.DataStoreHelper
import com.lagradost.cloudstream3.utils.DataStoreHelper.Account
import com.lagradost.cloudstream3.utils.UIHelper.enableEdgeToEdgeCompat
import com.lagradost.cloudstream3.utils.UIHelper.openActivity
import com.lagradost.cloudstream3.utils.UIHelper.setNavigationBarColorCompat
import com.lagradost.cloudstream4.AppSettings
import com.lagradost.cloudstream4.compose.CloudStreamThemeAppSettings
import com.lagradost.cloudstream4.state.SearchableData
import com.lagradost.cloudstream4.state.sortByInt
import kotlinx.collections.immutable.persistentMapOf

class AccountSelectActivity2 : FragmentActivity(), BiometricCallback {
    companion object {
        var hasLoggedIn: Boolean = false
        const val IS_FROM_MAIN_ACTIVITY = "isFromMainActivity"
        const val IS_EDITING_FROM_MAIN_ACTIVITY = "isEditingFromMainActivity"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val lastErrorFile = filesDir.resolve("last_error")
        if (lastErrorFile.exists()) {
            val errorText = runCatching { lastErrorFile.readText() }.getOrDefault("Unknown startup error")
            showCrashFallback(lastErrorFile, errorText)
            return
        }

        // Are we editing and coming from MainActivity?
        val isEditingFromMainActivity = intent.getBooleanExtra(IS_EDITING_FROM_MAIN_ACTIVITY, false)

        // Are we invoked from the main activity to edit it?
        val isFromMainActivity = intent.getBooleanExtra(IS_FROM_MAIN_ACTIVITY, false)

        /**
         * Sometimes we start this activity when we have already logged in
         * For example when using cloudstreamsearch://
         *
         * In those cases we want to just go to the main activity instantly
         **/
        if (hasLoggedIn && !isEditingFromMainActivity && !isFromMainActivity) {
            navigateToMainActivity()
            return
        }

        /**
         * Here we set the themes, this *can* be deferred for faster instant login,
         * but has some consequences that makes it undesirable even if it is slower
         *
         * CommonActivity.init : loads the correct locale for default_account
         * loadThemes : loads the correct color on the toast when logging in
         * */
        CommonActivity.init(this)
        loadThemes(this)
        enableEdgeToEdgeCompat()
        setNavigationBarColorCompat(R.attr.primaryBlackBackground)

        /**
         * To avoid touching the UI layer, we use the raw state before the viewmodel is created
         * to enable us to skip account selection but still use the ergonomics of AccountState
         * */
        val defaultName = getString(R.string.default_account)
        val defaultAccount = Account(
            keyIndex = 0,
            name = defaultName,
            defaultImageIndex = 0,
        )
        val initialState = AccountState(
            canEditAccount = isEditingFromMainActivity,
            lastLoginKeyIndex = DataStoreHelper.selectedKeyIndex,
            accounts = SearchableData.from(
                /** We must always have a default account
                 * even if DataStoreHelper.accounts.size = 0 */
                data = persistentMapOf(defaultAccount.keyIndex to defaultAccount)
                    .puttingAll(DataStoreHelper.accounts.associateBy { it.keyIndex }),
                sortedBy = sortByInt { it.keyIndex }
            )
        )

        val settings = AppSettings(this)
        val skipAccountSelection = settings.security.skipAccountSelection.get()

        /** Don't show account selection if there is only one account that exists */
        if (
            !isFromMainActivity &&
            !isEditingFromMainActivity &&
            (skipAccountSelection || initialState.accounts.data.size == 1)
        ) {
            /** We must have an account without a pin */
            val currentAccount = initialState.accounts.data[initialState.lastLoginKeyIndex]
            if (
                currentAccount != null &&
                currentAccount.lockPin == null
            ) {
                /**
                 * Show toast if we have many accounts,
                 * as it is unnecessary for 1 account
                 * */
                DataStoreHelper.setAccount(
                    currentAccount,
                    showToast = initialState.accounts.data.size > 1
                )
                /**
                 * We avoid using the viewmodel Login as we
                 * can return *before* we load Compose code!
                 * */
                navigateToMainActivity()
                return
            }
        }

        /**
         * If this app is locked with biometrics,
         * then require that on a startup that is not skipped!
         * */
        if (
            !isFromMainActivity &&
            !isEditingFromMainActivity &&
            isLayout(PHONE) &&
            settings.security.biometrics.get() &&
            deviceHasPasswordPinLock(this)
        ) {
            startBiometricAuthentication(
                this,
                R.string.biometric_authentication_title,
                false
            )
            promptInfo?.let { prompt ->
                biometricPrompt?.authenticate(prompt)
            }
        }

        setContent {
            val viewModel = viewModel<AccountViewModel2> {
                AccountViewModel2(
                    defaultAccount = defaultAccount,
                    initialState = initialState
                )
            }
            val state by viewModel.state.collectAsState()
            if (state.loggedInWith != null) {
                navigateToMainActivity()
            }
            CloudStreamThemeAppSettings {
                AccountScreen.Content(state, viewModel::onAction)
            }
        }
    }

    private fun showCrashFallback(lastErrorFile: java.io.File, errorText: String) {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.parseColor("#14100C"))
            setPadding(40, 80, 40, 40)
        }
        val title = TextView(this).apply {
            text = "SCENE Startup Error"
            setTextColor(Color.parseColor("#F2C14E"))
            textSize = 20f
        }
        val retryBtn = Button(this).apply {
            text = "Retry SCENE"
            setOnClickListener {
                runCatching { lastErrorFile.delete() }
                navigateToMainActivity()
            }
        }
        val copyBtn = Button(this).apply {
            text = "Copy Error Log"
            setOnClickListener {
                val cm = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                cm.setPrimaryClip(ClipData.newPlainText("scene_crash", errorText))
            }
        }
        val legacyBtn = Button(this).apply {
            text = "Open Classic CloudStream"
            setOnClickListener {
                runCatching { lastErrorFile.delete() }
                startActivity(Intent(this@AccountSelectActivity2, MainActivity::class.java))
                finish()
            }
        }
        val scroll = ScrollView(this).apply {
            val tv = TextView(this@AccountSelectActivity2).apply {
                text = errorText
                setTextColor(Color.parseColor("#F5EBDD"))
                textSize = 12f
            }
            addView(tv)
        }
        root.addView(title)
        root.addView(retryBtn)
        root.addView(copyBtn)
        root.addView(legacyBtn)
        root.addView(scroll)
        setContentView(root)
    }

    @SuppressLint("UnsafeIntentLaunch")
    private fun navigateToMainActivity() {
        hasLoggedIn = true
        val targetIntent = if (intent?.data != null) {
            Intent(intent).apply { setClass(this@AccountSelectActivity2, SceneFlutterActivity::class.java) }
        } else {
            Intent(this, SceneFlutterActivity::class.java)
        }
        startActivity(targetIntent)
        finish() // Finish the account selection activity
    }

    override fun onAuthenticationSuccess() {
        Log.i(BiometricAuthenticator.TAG, "Authentication successful in AccountSelectActivity")
    }

    override fun onAuthenticationError() {
        finish()
    }
}