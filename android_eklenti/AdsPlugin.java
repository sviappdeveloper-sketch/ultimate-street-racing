package com.sviapp.usr;

import android.app.Activity;
import android.util.Log;
import androidx.annotation.NonNull;
import com.google.android.gms.ads.AdError;
import com.google.android.gms.ads.AdRequest;
import com.google.android.gms.ads.FullScreenContentCallback;
import com.google.android.gms.ads.LoadAdError;
import com.google.android.gms.ads.MobileAds;
import com.google.android.gms.ads.RequestConfiguration;
import com.google.android.gms.ads.interstitial.InterstitialAd;
import com.google.android.gms.ads.interstitial.InterstitialAdLoadCallback;
import com.google.android.ump.ConsentInformation;
import com.google.android.ump.ConsentRequestParameters;
import com.google.android.ump.UserMessagingPlatform;
import java.util.HashSet;
import java.util.Set;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

/** One full-screen ad between races. The game talks to it through scripts/core/ads.gd. */
public class AdsPlugin extends GodotPlugin {
    private static final String TAG = "UsrAds";
    private static final String TEST_PUBLISHER = "ca-app-pub-3940256099942544";
    private static final long MAX_AGE_MS = 55 * 60 * 1000L; // Google drops ads after an hour
    private volatile InterstitialAd ad;
    private volatile long loadedAt;
    private String unit = "";
    private boolean started, loading;

    public AdsPlugin(Godot godot) { super(godot); }

    @NonNull @Override public String getPluginName() { return "UsrAds"; }

    @NonNull @Override public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> s = new HashSet<>();
        s.add(new SignalInfo("closed"));
        return s;
    }

    /** Asks for consent where the law wants it, then starts the ad service. */
    @UsedByGodot public void start(String unitId) {
        unit = unitId;
        final Activity a = getActivity();
        if (a == null) return;
        a.runOnUiThread(() -> {
            ConsentInformation info = UserMessagingPlatform.getConsentInformation(a);
            info.requestConsentInfoUpdate(a, new ConsentRequestParameters.Builder().build(),
                () -> UserMessagingPlatform.loadAndShowConsentFormIfRequired(a, e -> begin(info)),
                e -> { Log.i(TAG, "consent: " + e.getMessage()); begin(info); });
        });
    }

    private void begin(ConsentInformation info) {
        if (started || !(info.canRequestAds() || unit.startsWith(TEST_PUBLISHER))) return;
        started = true;
        MobileAds.setRequestConfiguration(new RequestConfiguration.Builder()
            .setMaxAdContentRating(RequestConfiguration.MAX_AD_CONTENT_RATING_PG).build());
        final Activity a = getActivity();
        if (a == null) return;
        new Thread(() -> MobileAds.initialize(a, st -> load())).start();
    }

    @UsedByGodot public boolean isReady() {
        return ad != null && System.currentTimeMillis() - loadedAt < MAX_AGE_MS;
    }

    @UsedByGodot public void load() {
        final Activity a = getActivity();
        if (a == null) return;
        a.runOnUiThread(() -> {
            if (!started || loading || isReady()) return;
            loading = true;
            InterstitialAd.load(a, unit, new AdRequest.Builder().build(), new InterstitialAdLoadCallback() {
                @Override public void onAdLoaded(@NonNull InterstitialAd x) {
                    ad = x; loadedAt = System.currentTimeMillis(); loading = false;
                    Log.i(TAG, "loaded");
                }
                @Override public void onAdFailedToLoad(@NonNull LoadAdError e) {
                    ad = null; loading = false;
                    Log.i(TAG, "load failed: " + e.getMessage());
                }
            });
        });
    }

    @UsedByGodot public void show() {
        final Activity a = getActivity();
        final InterstitialAd x = ad;
        ad = null;
        if (a == null || x == null) { emitSignal("closed"); return; }
        a.runOnUiThread(() -> {
            x.setFullScreenContentCallback(new FullScreenContentCallback() {
                @Override public void onAdDismissedFullScreenContent() { emitSignal("closed"); load(); }
                @Override public void onAdFailedToShowFullScreenContent(@NonNull AdError e) { emitSignal("closed"); load(); }
            });
            x.setImmersiveMode(true);
            x.show(a);
        });
    }
}
