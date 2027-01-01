// Ultimate Street Racing - iOS yaris sonu gecis reklami (Google AdMob).
// Android'deki AdsPlugin ile ayni arayuz: "UsrAds" tekil nesnesi,
// start(unit), isReady(), load(), show() ve "closed" sinyali.
// Once izin formu (UMP, gerekiyorsa), sonra reklam kimligi izni (ATT), sonra reklam servisi.

#include <godot_cpp/godot.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/object.hpp>
#include <godot_cpp/variant/string.hpp>

#import <UIKit/UIKit.h>
#import <AppTrackingTransparency/AppTrackingTransparency.h>
#import <GoogleMobileAds/GoogleMobileAds.h>
#import <UserMessagingPlatform/UserMessagingPlatform.h>

using namespace godot;

class UsrAds;
static UsrAds *g_single = nullptr;

static UIViewController *usr_root_vc() {
	UIWindow *win = nil;
	for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
		if (![s isKindOfClass:[UIWindowScene class]]) continue;
		for (UIWindow *w in ((UIWindowScene *)s).windows) {
			if (w.isKeyWindow) { win = w; break; }
		}
		if (win == nil && ((UIWindowScene *)s).windows.count > 0) win = ((UIWindowScene *)s).windows.firstObject;
		if (win) break;
	}
	UIViewController *vc = win.rootViewController;
	while (vc.presentedViewController) vc = vc.presentedViewController;
	return vc;
}

static void usr_emit_closed();

@interface UsrAdsBridge : NSObject <GADFullScreenContentDelegate>
@property(nonatomic, strong) GADInterstitialAd *ad;
@property(nonatomic, copy) NSString *unit;
@property(nonatomic) BOOL started;
@property(nonatomic) BOOL loading;
@end

@implementation UsrAdsBridge
- (void)begin {
	if (self.started) return;
	self.started = YES;
	UMPRequestParameters *params = [[UMPRequestParameters alloc] init];
	[UMPConsentInformation.sharedInstance requestConsentInfoUpdateWithParameters:params
		completionHandler:^(NSError *_Nullable err) {
			dispatch_async(dispatch_get_main_queue(), ^{
				[UMPConsentForm loadAndPresentIfRequiredFromViewController:usr_root_vc()
					completionHandler:^(NSError *_Nullable formErr) {
						dispatch_async(dispatch_get_main_queue(), ^{ [self askTracking]; });
					}];
			});
		}];
}
- (void)askTracking {
	// iOS izni yalnizca uygulama etkinken sorabiliyor: kisa bir gecikmeyle sor.
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
		if (@available(iOS 14, *)) {
			[ATTrackingManager requestTrackingAuthorizationWithCompletionHandler:^(ATTrackingManagerAuthorizationStatus st) {
				dispatch_async(dispatch_get_main_queue(), ^{ [self startAds]; });
			}];
		} else {
			[self startAds];
		}
	});
}
- (void)startAds {
	[[GADMobileAds sharedInstance] startWithCompletionHandler:^(GADInitializationStatus *_Nonnull status) {
		dispatch_async(dispatch_get_main_queue(), ^{ [self loadAd]; });
	}];
}
- (void)loadAd {
	if (self.loading || self.ad != nil || self.unit.length == 0) return;
	if (!UMPConsentInformation.sharedInstance.canRequestAds) return;
	self.loading = YES;
	[GADInterstitialAd loadWithAdUnitID:self.unit
		request:[GADRequest request]
		completionHandler:^(GADInterstitialAd *_Nullable ad, NSError *_Nullable error) {
			self.loading = NO;
			if (error != nil || ad == nil) return;
			self.ad = ad;
			self.ad.fullScreenContentDelegate = self;
		}];
}
- (void)showAd {
	GADInterstitialAd *a = self.ad;
	UIViewController *vc = usr_root_vc();
	if (a == nil || vc == nil) { usr_emit_closed(); return; }
	self.ad = nil;
	[a presentFromRootViewController:vc];
}
- (void)adDidDismissFullScreenContent:(id<GADFullScreenPresentingAd>)ad {
	usr_emit_closed();
	[self loadAd];
}
- (void)ad:(id<GADFullScreenPresentingAd>)ad didFailToPresentFullScreenContentWithError:(NSError *)error {
	usr_emit_closed();
	[self loadAd];
}
@end

static UsrAdsBridge *g_bridge = nil;

class UsrAds : public Object {
	GDCLASS(UsrAds, Object);

protected:
	static void _bind_methods() {
		ClassDB::bind_method(D_METHOD("start", "unit"), &UsrAds::start);
		ClassDB::bind_method(D_METHOD("isReady"), &UsrAds::isReady);
		ClassDB::bind_method(D_METHOD("load"), &UsrAds::load);
		ClassDB::bind_method(D_METHOD("show"), &UsrAds::show);
		ADD_SIGNAL(MethodInfo("closed"));
	}

public:
	void start(const String &unit) {
		if (g_bridge == nil) g_bridge = [[UsrAdsBridge alloc] init];
		g_bridge.unit = [NSString stringWithUTF8String:unit.utf8().get_data()];
		[g_bridge begin];
	}
	bool isReady() { return g_bridge != nil && g_bridge.ad != nil; }
	void load() { if (g_bridge != nil) [g_bridge loadAd]; }
	void show() {
		if (g_bridge == nil) { usr_emit_closed(); return; }
		[g_bridge showAd];
	}
};

static void usr_emit_closed() {
	if (g_single != nullptr) g_single->call_deferred("emit_signal", "closed");
}

static void initialize_usr_ads(ModuleInitializationLevel level) {
	if (level != MODULE_INITIALIZATION_LEVEL_SCENE) return;
	GDREGISTER_CLASS(UsrAds);
	g_single = memnew(UsrAds);
	Engine::get_singleton()->register_singleton("UsrAds", g_single);
}

static void uninitialize_usr_ads(ModuleInitializationLevel level) {
	if (level != MODULE_INITIALIZATION_LEVEL_SCENE) return;
	if (g_single != nullptr) {
		Engine::get_singleton()->unregister_singleton("UsrAds");
		memdelete(g_single);
		g_single = nullptr;
	}
}

extern "C" {
GDExtensionBool GDE_EXPORT usr_ads_init(GDExtensionInterfaceGetProcAddress p_get_proc_address,
		const GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *r_initialization) {
	godot::GDExtensionBinding::InitObject init_obj(p_get_proc_address, p_library, r_initialization);
	init_obj.register_initializer(initialize_usr_ads);
	init_obj.register_terminator(uninitialize_usr_ads);
	init_obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return init_obj.init();
}
}
