class_name StoryData
extends RefCounted
## Story and mission data of EFSANE MODU and KOVALAMACA. Pure data.
## target: klasik / eleme = worst finishing place that still wins; zaman = seconds for the whole race;
## drift = score; hiz = sum of the 5 speed cameras in km/h; kacak = seconds to stay free.
## Chase: the side is the mode ("kacak" or "polis"). Episode n of both sides is the same night.
## kacak: "seconds" to stay free. polis: "targets" vehicles to stop within "seconds".

const CAST := {
	"arda": {"name": "Arda", "helmet": Color(0.02, 0.30, 1.0), "suit": Color(0.05, 0.08, 0.20), "accent": Color(0.90, 0.92, 0.95), "style": 0},
	"rifat": {"name": "Rıfat Usta", "helmet": Color(0.35, 0.36, 0.34), "suit": Color(0.12, 0.20, 0.16), "accent": Color(0.85, 0.60, 0.20), "style": 1},
	"selim": {"name": "Selim Abi", "helmet": Color(0.05, 0.12, 0.45), "suit": Color(0.08, 0.08, 0.10), "accent": Color(0.90, 0.92, 0.95), "style": 0},
	"anons": {"name": "Tur Sunucusu", "helmet": Color(0.85, 0.87, 0.90), "suit": Color(0.20, 0.05, 0.30), "accent": Color(0.95, 0.75, 0.05), "style": 2},
	"nevzat": {"name": "Nevzat \"Balyoz\"", "helmet": Color(0.95, 0.45, 0.02), "suit": Color(0.10, 0.08, 0.07), "accent": Color(0.95, 0.80, 0.10), "style": 3},
	"tuna": {"name": "Tuna \"Gölge\"", "helmet": Color(0.05, 0.05, 0.06), "suit": Color(0.07, 0.06, 0.10), "accent": Color(0.45, 0.10, 0.75), "style": 4},
	"kenji": {"name": "Kenji \"Fırça\"", "helmet": Color(0.92, 0.92, 0.90), "suit": Color(0.60, 0.03, 0.05), "accent": Color(0.03, 0.03, 0.04), "style": 5},
	"viktor": {"name": "Viktor \"Buz\"", "helmet": Color(0.55, 0.85, 0.95), "suit": Color(0.80, 0.86, 0.90), "accent": Color(0.02, 0.25, 0.55), "style": 2},
	"levent": {"name": "Levent \"Zirve\"", "helmet": Color(0.80, 0.62, 0.15), "suit": Color(0.02, 0.02, 0.02), "accent": Color(0.95, 0.95, 0.92), "style": 4},
	"emre": {"name": "Emre", "helmet": Color(0.90, 0.75, 0.05), "suit": Color(0.10, 0.14, 0.18), "accent": Color(0.02, 0.55, 0.62), "style": 1},
	"cem": {"name": "Cem", "helmet": Color(0.03, 0.45, 0.22), "suit": Color(0.14, 0.14, 0.14), "accent": Color(0.90, 0.90, 0.90), "style": 3},
	"yalcin": {"name": "Komiser Yalçın", "helmet": Color(0.03, 0.08, 0.30), "suit": Color(0.02, 0.05, 0.18), "accent": Color(0.90, 0.92, 0.95), "style": 0},
	"merkez": {"name": "Merkez", "helmet": Color(0.80, 0.82, 0.85), "suit": Color(0.03, 0.07, 0.22), "accent": Color(0.10, 0.45, 0.90), "style": 2},
	"sarp": {"name": "Sarp Ergin", "helmet": Color(0.20, 0.20, 0.22), "suit": Color(0.16, 0.15, 0.14), "accent": Color(0.70, 0.05, 0.05), "style": 5},
}

const CHAPTERS := [
	{
		"id": "b1", "title": "Abimin Anahtarı", "place": "İstanbul ve çevresi",
		"intro": [
			{"who": "rifat", "text": "Şu kapıdan giren her arabanın derdini sesinden anlarım. Seninki yetim gibi ötüyor."},
			{"who": "arda", "text": "Abimin arabası. Selim Aksoy. Belki hatırlarsın, usta."},
			{"who": "rifat", "text": "...Hatırlarım. Tornavidayı ver."},
			{"who": "arda", "text": "Son yarışta ne olduğunu öğreneceğim. Anlatan yok, ben de listeye giriyorum."},
			{"who": "rifat", "text": "Listeye dilekçeyle girilmez. Önde bitirirsen adını yazarlar."},
		],
		"boss": {"who": "nevzat", "name": "Nevzat", "nick": "Balyoz", "car": "yagiz", "style": 3,
			"helmet": Color(0.95, 0.45, 0.02), "suit": Color(0.10, 0.08, 0.07), "accent": Color(0.95, 0.80, 0.10),
			"text": "Sanayinin gürültülü kralı. Kapıyı kapatır, yol vermez, sonra da alınır."},
		"events": [
			{"id": "b1_1", "title": "İlk Tur", "track": "halic", "mode": "klasik", "laps": 2, "rivals": 3, "target": 3,
				"weather": "acik", "tod": "gunduz", "traffic": false, "money": 800, "xp": 100,
				"brief": "İlk yarış. İlk üçe gir, sponsorlar seni görsün.",
				"before": [
					{"who": "rifat", "text": "Haliç'te ilk viraj kalabalık olur. Kahramanlık yapma, boşluğu bekle."},
					{"who": "arda", "text": "Ya boşluk gelmezse?"},
					{"who": "rifat", "text": "Gelir. Herkes senin kadar acemi."},
				],
				"after_win": [
					{"who": "anons", "text": "Yeni isim, eski araba: Aksoy! Bu soyadı bir yerden hatırlıyoruz."},
					{"who": "rifat", "text": "Hatırlasınlar. Sen arabayı soğumadan dükkâna getir."},
				],
				"after_lose": [
					{"who": "rifat", "text": "Gaza basmayı biliyorsun. Sıra frende."},
					{"who": "arda", "text": "Bir daha."},
				]},
			{"id": "b1_2", "title": "Ayçiçeği Radarı", "track": "ova", "mode": "hiz", "laps": 1, "rivals": 0, "target": 1080,
				"weather": "acik", "tod": "gunduz", "traffic": false, "money": 900, "xp": 110,
				"brief": "Beş hız kamerası. Toplam hız 1080'i geçmeli.",
				"before": [
					{"who": "rifat", "text": "Trakya düzlüğü. Kameraya girerken nitro elinde kalmasın."},
					{"who": "arda", "text": "Fotoğrafta güzel çıkmam şart mı?"},
					{"who": "rifat", "text": "Hızlı çık yeter. Sponsor yüzüne değil, rakama bakıyor."},
				],
				"after_win": [
					{"who": "rifat", "text": "Rakam iyi. Ayçiçekleri bile döndü baktı."},
					{"who": "arda", "text": "Onlar güneşe bakıyordu usta."},
				],
				"after_lose": [
					{"who": "rifat", "text": "Kameraya fren yaparak girilmez. Trafik cezasından kalma alışkanlık o."},
				]},
			{"id": "b1_3", "title": "Yağmurda Ders", "track": "yayla", "mode": "drift", "laps": 1, "rivals": 0, "target": 8000,
				"weather": "yagmur", "tod": "gunduz", "traffic": false, "money": 1000, "xp": 120,
				"brief": "Islak yayla virajlarında 8000 drift puanı topla.",
				"before": [
					{"who": "rifat", "text": "Abin bu virajları yan dönerdi. Ben de kenarda dua ederdim."},
					{"who": "arda", "text": "Onu izledin demek."},
					{"who": "rifat", "text": "Yola bak. Islak zemin laf dinlemez."},
				],
				"after_win": [
					{"who": "arda", "text": "Arkası kayınca elim kendiliğinden düzeltti."},
					{"who": "rifat", "text": "Kendiliğinden değil. Kan çekiyor."},
				],
				"after_lose": [
					{"who": "rifat", "text": "Gazı kesersen araba toparlar, puan toparlamaz. Tekrar."},
				]},
			{"id": "b1_4", "title": "Akşam Köprüsü", "track": "bogaz", "mode": "zaman", "laps": 2, "rivals": 0, "target": 112,
				"weather": "acik", "tod": "aksam", "traffic": false, "money": 1100, "xp": 130,
				"brief": "İki turu 112 saniyenin altında bitir.",
				"before": [
					{"who": "rifat", "text": "Rakip yok. Sadece sen, köprü ve saat."},
					{"who": "arda", "text": "En kolayı bu galiba."},
					{"who": "rifat", "text": "Saat hiç hata yapmaz. En zoru bu."},
				],
				"after_win": [
					{"who": "anons", "text": "Süre listeye işlendi. Balyoz'un garajında bir bardak kırılmış diyorlar."},
					{"who": "rifat", "text": "Alışkındır. Garajında plastik bardak kullanır."},
				],
				"after_lose": [
					{"who": "rifat", "text": "Virajı geniş al, erken gazla. Saati utandır."},
				]},
			{"id": "b1_5", "title": "Eleme Gecesi", "track": "halic", "mode": "eleme", "laps": 3, "rivals": 3, "target": 1,
				"weather": "acik", "tod": "gece", "traffic": true, "money": 1300, "xp": 150,
				"brief": "Her turda sonuncu elenir. Trafiğe dikkat, sona sen kal.",
				"before": [
					{"who": "nevzat", "text": "Aksoy'un kardeşi! Abin de iyi sürerdi. Satana kadar."},
					{"who": "arda", "text": "Satmadı."},
					{"who": "nevzat", "text": "Öyle mi? Sona kal da konuşalım."},
				],
				"after_win": [
					{"who": "nevzat", "text": "Fena değil. Ama daha benimle yarışmadın."},
					{"who": "arda", "text": "Gün ver."},
					{"who": "nevzat", "text": "Gece veririm. Gündüz uyuyorum."},
				],
				"after_lose": [
					{"who": "rifat", "text": "Laf virajda duyulmaz. Kulağını yola ver."},
				]},
			{"id": "b1_6", "title": "Liman Kestirmesi", "track": "konteyner", "mode": "kacak", "laps": 2, "rivals": 0, "target": 60,
				"weather": "yagmur", "tod": "gece", "traffic": false, "money": 1400, "xp": 160,
				"brief": "İzinsiz gösteri yarışı basıldı. 60 saniye yakalanma.",
				"before": [
					{"who": "rifat", "text": "Organizatör izin almayı unutmuş. Polis unutmaz."},
					{"who": "arda", "text": "Ben ne yapayım?"},
					{"who": "rifat", "text": "Konteynerlerin arasından sessizce sıvış. Sorular sonra."},
				],
				"after_win": [
					{"who": "arda", "text": "Atlattım. Kalbim hâlâ limanda."},
					{"who": "rifat", "text": "Güzel. Bundan sonra izin kâğıdını görmeden start yok."},
				],
				"after_lose": [
					{"who": "rifat", "text": "Cezayı yarış parandan ödedik. Makbuzu çerçevelet, ders olsun."},
				]},
			{"id": "b1_7", "title": "Balyoz Düellosu", "track": "bogaz", "mode": "klasik", "laps": 2, "rivals": 1, "target": 1,
				"weather": "acik", "tod": "gece", "traffic": false, "money": 4000, "xp": 300,
				"brief": "Teke tek. Balyoz kapıyı kapatır; dışından dolaş.",
				"before": [
					{"who": "nevzat", "text": "Kural basit. Ben öndeyim, sen de arkamda keyfini çıkarırsın."},
					{"who": "arda", "text": "Kazanırsam o gece ne gördüğünü anlatacaksın."},
					{"who": "nevzat", "text": "Kazanamazsan arabanın aynaları benim."},
					{"who": "rifat", "text": "Kendine bakmaktan sıkılmış herhalde."},
				],
				"after_win": [
					{"who": "nevzat", "text": "Tamam. O gece abin son virajda ayağını çekti. Göz göre göre."},
					{"who": "arda", "text": "Neden?"},
					{"who": "nevzat", "text": "Onu Gölge'ye sor. Arkasındaki arabada o vardı."},
				],
				"after_lose": [
					{"who": "nevzat", "text": "Aynalar dursun. Acıdım."},
					{"who": "rifat", "text": "Sağdan değil, dışından. Bir daha dene."},
				]},
		],
	},
	{
		"id": "b2", "title": "Gölgenin İzi", "place": "Anadolu ve Akdeniz",
		"intro": [
			{"who": "rifat", "text": "Gölge konuşmaz. Peşine düşersin, o da senin peşine düşer."},
			{"who": "arda", "text": "Nasıl yani?"},
			{"who": "rifat", "text": "Bütün yarış arkanda durur. Son virajda artık durmaz."},
			{"who": "arda", "text": "Abimin arkasında da mı öyle durdu?"},
			{"who": "rifat", "text": "...Çayın soğuyor."},
		],
		"boss": {"who": "tuna", "name": "Tuna", "nick": "Gölge", "car": "golge", "style": 4,
			"helmet": Color(0.05, 0.05, 0.06), "suit": Color(0.07, 0.06, 0.10), "accent": Color(0.45, 0.10, 0.75),
			"text": "Az konuşur, rüzgârının içine saklanır. Son virajda ortaya çıkar."},
		"events": [
			{"id": "b2_1", "title": "Peri Bacaları", "track": "peribacalari", "mode": "klasik", "laps": 2, "rivals": 3, "target": 3,
				"weather": "acik", "tod": "gunduz", "traffic": false, "money": 1800, "xp": 170,
				"brief": "Kapadokya turunda ilk üçe gir.",
				"before": [
					{"who": "anons", "text": "Listenin ikinci basamağına giden yol taşların arasından geçiyor."},
					{"who": "rifat", "text": "Balonlara bakma. Onlar yarışmıyor."},
				],
				"after_win": [
					{"who": "arda", "text": "Siyah bir araba tur boyunca tepede bekledi."},
					{"who": "rifat", "text": "Seni tartıyor. Ağır gel."},
				],
				"after_lose": [
					{"who": "rifat", "text": "Manzara güzeldi, değil mi? Dördüncüye manzara ödülü yok."},
				]},
			{"id": "b2_2", "title": "Zeytin Yolu", "track": "ege", "mode": "zaman", "laps": 2, "rivals": 0, "target": 114,
				"weather": "acik", "tod": "gunduz", "traffic": false, "money": 2000, "xp": 180,
				"brief": "İki turu 114 saniyenin altında bitir.",
				"before": [
					{"who": "rifat", "text": "Antik tiyatronun yanından geçeceksin. Alkış bekleme, seyircisi iki bin yıl önce dağıldı."},
				],
				"after_win": [
					{"who": "anons", "text": "Aksoy bir saniye daha kopardı! Liste hareketleniyor."},
					{"who": "arda", "text": "Usta, biri süre kâğıdımı almış."},
					{"who": "rifat", "text": "Siyah eldivenli miydi?"},
				],
				"after_lose": [
					{"who": "rifat", "text": "Kıyıda rüzgâr iter. Direksiyonu sıkma, yönlendir."},
				]},
			{"id": "b2_3", "title": "Ringde Sona Kalmak", "track": "anadolu", "mode": "eleme", "laps": 3, "rivals": 3, "target": 1,
				"weather": "acik", "tod": "gunduz", "traffic": false, "money": 2200, "xp": 190,
				"brief": "Üç turluk eleme. Her turda sonuncu gider.",
				"before": [
					{"who": "arda", "text": "Gerçek pist. Kaldırım yok, bahane yok."},
					{"who": "rifat", "text": "Bahane her yerde bulunur. Sen arama."},
				],
				"after_win": [
					{"who": "tuna", "text": "Abin gibi fren yapıyorsun."},
					{"who": "arda", "text": "Sen Gölge'sin. Dur, bir şey soracağım!"},
					{"who": "tuna", "text": "Toros. Gece. Hazır olunca."},
				],
				"after_lose": [
					{"who": "rifat", "text": "İlk turda lider olman gerekmiyor. Sonuncu olmaman yeter."},
				]},
			{"id": "b2_4", "title": "Yağmurlu Rıhtım", "track": "konteyner", "mode": "drift", "laps": 2, "rivals": 0, "target": 15000,
				"weather": "yagmur", "tod": "gece", "traffic": false, "money": 2500, "xp": 200,
				"brief": "Mersin limanında 15000 drift puanı.",
				"before": [
					{"who": "rifat", "text": "Sponsor yan dönen araba istiyor. Para ondan, lastik bizden."},
					{"who": "arda", "text": "Vinçlerin altında mı?"},
					{"who": "rifat", "text": "Vinçlere değil, virajlara yakın dur."},
				],
				"after_win": [
					{"who": "arda", "text": "Sponsor parayı gönderdi. Lastiklerden geriye hatıra kaldı."},
					{"who": "rifat", "text": "Hatırayla yarışılmaz. Yenisini alırız."},
				],
				"after_lose": [
					{"who": "rifat", "text": "Komboyu koparma. Duvara değersen baştan sayar."},
				]},
			{"id": "b2_5", "title": "Gece Radarı", "track": "kiyi_ringi", "mode": "hiz", "laps": 2, "rivals": 0, "target": 1350,
				"weather": "acik", "tod": "gece", "traffic": false, "money": 2700, "xp": 210,
				"brief": "Kıyı Ringi'nde beş kameranın toplamı 1350 olsun.",
				"before": [
					{"who": "rifat", "text": "Gölge bu pistte kameraları ezbere bilir. Sen de ezberle."},
				],
				"after_win": [
					{"who": "tuna", "text": "Selim dördüncü kamerada hep nitro saklardı."},
					{"who": "arda", "text": "Sen onu iyi tanıyorsun."},
					{"who": "tuna", "text": "Üç yıl arkasından baktım. İnsan öğreniyor."},
				],
				"after_lose": [
					{"who": "rifat", "text": "Nitroyu düzlüğe sakla. Virajda yakılan nitro sadece ışık yapar."},
				]},
			{"id": "b2_6", "title": "Kıyıdan Kaçış", "track": "ege", "mode": "kacak", "laps": 2, "rivals": 0, "target": 75,
				"weather": "acik", "tod": "aksam", "traffic": true, "money": 2900, "xp": 220,
				"brief": "Kapalı yola sapan konvoyu polis gördü. 75 saniye yakalanma.",
				"before": [
					{"who": "rifat", "text": "Yanlış tabela yüzünden kapalı yola girdiniz. Anlatırsın ama sonra."},
					{"who": "arda", "text": "Sonra derken?"},
					{"who": "rifat", "text": "Avukatın parasını kazandıktan sonra."},
				],
				"after_win": [
					{"who": "arda", "text": "Kurtuldum. Gölge de aynı yoldan kaçtı, bana yol gösterdi."},
					{"who": "rifat", "text": "Tuna yol göstermez. Demek bir şeyi merak ediyor."},
				],
				"after_lose": [
					{"who": "rifat", "text": "Komiser nazikti, ceza değildi. Toparlan."},
				]},
			{"id": "b2_7", "title": "Gölge Düellosu", "track": "toros", "mode": "klasik", "laps": 2, "rivals": 1, "target": 1,
				"weather": "acik", "tod": "gece", "traffic": false, "money": 8000, "xp": 350,
				"brief": "Toroslar'da gece düellosu. Son viraja kadar önde kal.",
				"before": [
					{"who": "tuna", "text": "Işıklarımı söndürmeyeceğim. Ama görmeyeceksin."},
					{"who": "arda", "text": "O gece de arkasında böyle mi durdun?"},
					{"who": "tuna", "text": "Kazan. Gördüğümü anlatırım. Arabayı da alırsın."},
				],
				"after_win": [
					{"who": "tuna", "text": "O gece, son virajdan önce abinin stop lambası üç kez yanıp söndü."},
					{"who": "arda", "text": "Fren mi yaptı?"},
					{"who": "tuna", "text": "Pedalı pompaladı. İnsan bunu fren tutmayınca yapar."},
					{"who": "tuna", "text": "Al, anahtar. Nocturne N senin. Gerisini Uzak Doğu'da Kenji bilir."},
				],
				"after_lose": [
					{"who": "tuna", "text": "Son viraja baktın. Aynaya da bakacaktın."},
					{"who": "rifat", "text": "İç tarafı kapat. Orası onun evi."},
				]},
		],
	},
	{
		"id": "b3", "title": "Doğunun Fırçası", "place": "Japonya ve Okyanus",
		"intro": [
			{"who": "rifat", "text": "Sponsor uçak bileti vermiş. Ekonomi. Arabaya daha iyi davranıyorlar."},
			{"who": "arda", "text": "Tuna fren lambasından bahsetti. Sen ne diyorsun?"},
			{"who": "rifat", "text": "Karanlıkta insan olmayan şeyi de görür."},
			{"who": "arda", "text": "Usta, yüzün bembeyaz."},
			{"who": "rifat", "text": "Uçak tutuyor. Daha binmedim ama tutuyor."},
		],
		"boss": {"who": "kenji", "name": "Kenji", "nick": "Fırça", "car": "kivilcim", "style": 5,
			"helmet": Color(0.92, 0.92, 0.90), "suit": Color(0.60, 0.03, 0.05), "accent": Color(0.03, 0.03, 0.04),
			"text": "Virajı yan alır, asfalta imza atar. Kibardır; yine de yol vermez."},
		"events": [
			{"id": "b3_1", "title": "Neon Yağmuru", "track": "neon", "mode": "klasik", "laps": 2, "rivals": 3, "target": 2,
				"weather": "yagmur", "tod": "gece", "traffic": true, "money": 3400, "xp": 220,
				"brief": "Islak Tokyo'da ilk ikiye gir.",
				"before": [
					{"who": "anons", "text": "Efsane Turu Doğu ayağında! Yağmur ücretsiz."},
					{"who": "rifat", "text": "Tabelaları okuma. Zaten okuyamazsın."},
				],
				"after_win": [
					{"who": "kenji", "text": "Aksoy, ha. Sizin aile frene geç basar."},
					{"who": "arda", "text": "Abimi tanıyor musun?"},
					{"who": "kenji", "text": "Onun çizgisini tanırım. Önce kendi çizgini göster."},
				],
				"after_lose": [
					{"who": "rifat", "text": "Neon gözünü alıyor. Farın gösterdiği yere sür."},
				]},
			{"id": "b3_2", "title": "Ada Radarı", "track": "tropik", "mode": "hiz", "laps": 2, "rivals": 0, "target": 1260,
				"weather": "acik", "tod": "gunduz", "traffic": false, "money": 3700, "xp": 240,
				"brief": "Tropik adada toplam hız 1260.",
				"before": [
					{"who": "rifat", "text": "Sahil, orman, köy. Köyde yavaşla desem de yavaşlamayacaksın. Yol kapalı zaten."},
				],
				"after_win": [
					{"who": "arda", "text": "Rakam tuttu. Burada tatil yapan insanlar var, biliyor muydun?"},
					{"who": "rifat", "text": "Onlara sponsor gerekmiyor."},
				],
				"after_lose": [
					{"who": "rifat", "text": "Ormandan çıkışta nitro. İçinde değil, çıkışında."},
				]},
			{"id": "b3_3", "title": "Akçaağaç Geçidi", "track": "gecit", "mode": "drift", "laps": 2, "rivals": 0, "target": 18500,
				"weather": "acik", "tod": "aksam", "traffic": false, "money": 4000, "xp": 250,
				"brief": "Sonbahar virajlarında 18500 drift puanı.",
				"before": [
					{"who": "kenji", "text": "Burada viraj saymayız. Her viraj bir cümledir."},
					{"who": "arda", "text": "Benimkiler devrik olabilir."},
					{"who": "kenji", "text": "Olsun. Yarım kalmasın."},
				],
				"after_win": [
					{"who": "kenji", "text": "Güzel yazı. Abin de böyle yazardı; sonuncusu hariç."},
					{"who": "arda", "text": "Sonuncusunda ne vardı?"},
					{"who": "kenji", "text": "Nokta. Vaktinden erken konmuş bir nokta."},
				],
				"after_lose": [
					{"who": "kenji", "text": "Fırçayı bastırdın. Hafif tut, araba kendi döner."},
				]},
			{"id": "b3_4", "title": "Lav Kıyısında Saat", "track": "volkan", "mode": "zaman", "laps": 2, "rivals": 0, "target": 108,
				"weather": "acik", "tod": "aksam", "traffic": false, "money": 4300, "xp": 260,
				"brief": "Volkan Adası'nda iki tur, 108 saniye.",
				"before": [
					{"who": "rifat", "text": "Yanardağ uyuyor diyorlar. Sen yine de oyalanma."},
				],
				"after_win": [
					{"who": "anons", "text": "Aksoy listede üçüncü basamağın kapısında!"},
					{"who": "arda", "text": "Abim de buraya kadar gelmiş miydi?"},
					{"who": "rifat", "text": "Buraya da geldi, ötesine de."},
				],
				"after_lose": [
					{"who": "rifat", "text": "Tünelde gaz kesiyorsun. Tavan sana bir şey yapmaz."},
				]},
			{"id": "b3_5", "title": "Neon Labirent", "track": "neon", "mode": "kacak", "laps": 3, "rivals": 0, "target": 90,
				"weather": "acik", "tod": "gece", "traffic": true, "money": 4600, "xp": 270,
				"brief": "Gece buluşması dağıtıldı. 90 saniye izini kaybettir.",
				"before": [
					{"who": "kenji", "text": "Belediye izni yarın başlıyormuş. Biz bir gün erken geldik."},
					{"who": "arda", "text": "Turda takvim tutan biri yok mu?"},
					{"who": "kenji", "text": "Koş. Yani sür."},
				],
				"after_win": [
					{"who": "arda", "text": "Kimse arkamda yok. Galiba kaybolan benim."},
					{"who": "kenji", "text": "Kaybolmayı bilen yakalanmaz."},
				],
				"after_lose": [
					{"who": "kenji", "text": "Aynı sokağa üç kez girdin. Polis de sayabiliyor."},
				]},
			{"id": "b3_6", "title": "Sahilde Eleme", "track": "tropik", "mode": "eleme", "laps": 3, "rivals": 3, "target": 1,
				"weather": "yagmur", "tod": "aksam", "traffic": false, "money": 4900, "xp": 280,
				"brief": "Muson bastırdı. Üç turda sona kal.",
				"before": [
					{"who": "kenji", "text": "Bunu geçersen geçitte beklerim."},
					{"who": "arda", "text": "Çay da var mı?"},
					{"who": "kenji", "text": "Kazanana var."},
				],
				"after_win": [
					{"who": "kenji", "text": "Hazırsın. Yarın akşam, yapraklar kuruyken."},
				],
				"after_lose": [
					{"who": "rifat", "text": "Islak yolda ilk fren erken olur. Gurur sonra gelir."},
				]},
			{"id": "b3_7", "title": "Fırça Düellosu", "track": "gecit", "mode": "klasik", "laps": 2, "rivals": 1, "target": 1,
				"weather": "acik", "tod": "aksam", "traffic": false, "money": 14000, "xp": 420,
				"brief": "Kenji ile teke tek. Virajda sabırlı, çıkışta acımasız ol.",
				"before": [
					{"who": "kenji", "text": "Kazanırsan abinin bana bıraktığı mektubu okursun."},
					{"who": "arda", "text": "Mektup mu? Üç yıldır sende mi duruyor?"},
					{"who": "kenji", "text": "Biri yeterince hızlı gelirse ver dedi. Yavaşlar zarf açmasın diye."},
				],
				"after_win": [
					{"who": "kenji", "text": "Buyur. Kısa yazmış."},
					{"who": "selim", "text": "Bunu okuyan aileden biriyse: kurcalama. Bazı yarışlar kaybedilince biter."},
					{"who": "arda", "text": "Bitmemiş abi. Ben hâlâ sürüyorum."},
					{"who": "kenji", "text": "Kutupta Buz var. O gecenin bütün sayıları onda."},
				],
				"after_lose": [
					{"who": "kenji", "text": "Acele ettin. Mektup bekler, o alışkın."},
				]},
		],
	},
	{
		"id": "b4", "title": "Kum ve Buz", "place": "Dubai, çöller ve kutup",
		"intro": [
			{"who": "arda", "text": "Kenji'ye göre Buz o gece zaman hakemiymiş. Her arabanın kaydı ondaymış."},
			{"who": "rifat", "text": "Kayıt dediğin eskir, silinir."},
			{"who": "arda", "text": "Usta, gerçeği öğrenmemi istiyor musun?"},
			{"who": "rifat", "text": "...Lastik basıncına bak."},
		],
		"boss": {"who": "viktor", "name": "Viktor", "nick": "Buz", "car": "atmaca", "style": 2,
			"helmet": Color(0.55, 0.85, 0.95), "suit": Color(0.80, 0.86, 0.90), "accent": Color(0.02, 0.25, 0.55),
			"text": "Eski zaman hakemi. Her turu aynı saniyede döner, hiçbir sayıyı unutmaz."},
		"events": [
			{"id": "b4_1", "title": "Çöl Radarı", "track": "coloto", "mode": "hiz", "laps": 2, "rivals": 0, "target": 1250,
				"weather": "acik", "tod": "aksam", "traffic": true, "money": 5800, "xp": 290,
				"brief": "Çöl otoyolunda toplam hız 1250. Trafik var.",
				"before": [
					{"who": "viktor", "text": "Dosyayı açmam için önce veri üretmelisin. 1250. Yuvarlak sayı severim."},
					{"who": "arda", "text": "Ya 1249 olursa?"},
					{"who": "viktor", "text": "Olursa 1249 olur. Ben de üzülmem."},
				],
				"after_win": [
					{"who": "viktor", "text": "Yeterli. Dosyanın ilk sayfasını hak ettin."},
					{"who": "arda", "text": "İlk sayfada ne var?"},
					{"who": "viktor", "text": "İçindekiler."},
				],
				"after_lose": [
					{"who": "viktor", "text": "Eksik. Sayılar duygusal değildir."},
				]},
			{"id": "b4_2", "title": "Marina Gecesi", "track": "marina", "mode": "klasik", "laps": 2, "rivals": 3, "target": 2,
				"weather": "acik", "tod": "gece", "traffic": true, "money": 6200, "xp": 300,
				"brief": "Gökdelenlerin arasında ilk ikiye gir.",
				"before": [
					{"who": "anons", "text": "Ödül büyük, sponsor mutlu, yol dar!"},
					{"who": "rifat", "text": "Trafiğin arasından geçerken nitroyu cebinde tut."},
				],
				"after_win": [
					{"who": "viktor", "text": "İkinci sayfa: Selim Aksoy, son tur, son viraja kadar 2,8 saniye önde."},
					{"who": "arda", "text": "O kadar öndeyken kim yarış satar?"},
					{"who": "viktor", "text": "Güzel soru. Cevabı satan biri değil."},
				],
				"after_lose": [
					{"who": "rifat", "text": "Camlara yansıyan araba sensin. Ona yol verme."},
				]},
			{"id": "b4_3", "title": "Kum Fırtınası", "track": "sahra", "mode": "eleme", "laps": 3, "rivals": 3, "target": 1,
				"weather": "firtina", "tod": "gunduz", "traffic": false, "money": 6600, "xp": 310,
				"brief": "Göz gözü görmüyor. Üç turda sona kal.",
				"before": [
					{"who": "viktor", "text": "Görüş on beş metre. Rakiplerin tahmini: sen ilk elenirsin."},
					{"who": "arda", "text": "Tahmini kim yaptı?"},
					{"who": "viktor", "text": "Rakiplerin. Ben tahmin yapmam."},
				],
				"after_win": [
					{"who": "rifat", "text": "Dönüşte hava filtresinden koca bir plaj çıkacak."},
					{"who": "arda", "text": "Usta, telefonda sesin titriyor."},
					{"who": "rifat", "text": "Hat kötü."},
				],
				"after_lose": [
					{"who": "viktor", "text": "Kuma değil, pistin kenar taşlarına bak."},
				]},
			{"id": "b4_4", "title": "Kanyon Saati", "track": "kanyon", "mode": "zaman", "laps": 2, "rivals": 0, "target": 121,
				"weather": "acik", "tod": "gunduz", "traffic": false, "money": 7100, "xp": 330,
				"brief": "Kızıl Kanyon'da iki tur, 121 saniye.",
				"before": [
					{"who": "viktor", "text": "Abin burada 119 yaptı. Sana iki saniye indirim."},
					{"who": "arda", "text": "Hakemlerin indirim yaptığını bilmiyordum."},
					{"who": "viktor", "text": "Eski hakemim."},
				],
				"after_win": [
					{"who": "viktor", "text": "Üçüncü sayfa: son virajdan önce fren basıncı. Sıfıra düşüyor."},
					{"who": "arda", "text": "Araba arızalıymış... Niye söylemedi?"},
					{"who": "viktor", "text": "Arıza bildiren araca bakım kaydı sorulur. Kimin baktığı ortaya çıkar."},
				],
				"after_lose": [
					{"who": "viktor", "text": "Köprüden sonra 0,6 saniye kaybediyorsun. Her tur. İstikrarlı bir hata."},
				]},
			{"id": "b4_5", "title": "Pist 34", "track": "pist34", "mode": "kacak", "laps": 2, "rivals": 0, "target": 110,
				"weather": "acik", "tod": "gece", "traffic": false, "money": 7600, "xp": 340,
				"brief": "Pist izni saat on ikide bitti. 110 saniye kaç.",
				"before": [
					{"who": "arda", "text": "Buz, izin bitti diyorlar!"},
					{"who": "viktor", "text": "Saat 00.01. Haklılar."},
					{"who": "arda", "text": "Sen nereye?"},
					{"who": "viktor", "text": "Ben 23.59'da çıktım."},
				],
				"after_win": [
					{"who": "arda", "text": "Kurtuldum. Şimdi biri bana bakım kaydını göstersin."},
					{"who": "viktor", "text": "Kutupta. Beni geçersen."},
				],
				"after_lose": [
					{"who": "viktor", "text": "Uçak pistinde saklanacak yer az. Hız tek siperin."},
				]},
			{"id": "b4_6", "title": "Fren Kaydı", "track": "marina", "mode": "drift", "laps": 2, "rivals": 0, "target": 13500,
				"weather": "acik", "tod": "gece", "traffic": false, "money": 8200, "xp": 360,
				"brief": "Uçuş parası için drift gösterisi: 13500 puan.",
				"before": [
					{"who": "rifat", "text": "Arda, kutba gitmesen olmaz mı? Yeterince kazandın."},
					{"who": "arda", "text": "Parayı mı diyorsun, cevabı mı?"},
					{"who": "rifat", "text": "Evdeki arabayı diyorum. Sağlam dönsün."},
				],
				"after_win": [
					{"who": "arda", "text": "Bilet parası tamam."},
					{"who": "rifat", "text": "Frenlerini ben kontrol edeceğim. İki kere. Üç kere."},
				],
				"after_lose": [
					{"who": "rifat", "text": "Belki de işarettir. ...Yok, yine dene."},
				]},
			{"id": "b4_7", "title": "Buz Düellosu", "track": "kutup", "mode": "klasik", "laps": 2, "rivals": 1, "target": 1,
				"weather": "acik", "tod": "gece", "traffic": false, "money": 20000, "xp": 500,
				"brief": "Kuzey ışıkları altında Buz'la teke tek. Tek hata yeter.",
				"before": [
					{"who": "viktor", "text": "Tur sürem sabittir. Geçmek için yalnızca daha iyi olman gerekir."},
					{"who": "arda", "text": "Yalnızca."},
					{"who": "viktor", "text": "Kazanırsan son sayfa senin: bakım fişi."},
				],
				"after_win": [
					{"who": "viktor", "text": "Fiş burada. Tarih yarış günü. İmza: R. Usta."},
					{"who": "arda", "text": "Rıfat... Usta?"},
					{"who": "rifat", "text": "Fren hortumunun yenisi gelmemişti. Eskisini taktım. Start verilince yerde fren sıvısını gördüm."},
					{"who": "rifat", "text": "Telsizden \"ayağını çek\" dedim. Çekti. Sonra Selim \"Sakın konuşma, dükkânın kapanır\" dedi."},
					{"who": "arda", "text": "Üç yıl çayını içtim usta. Üç yıl sustun."},
				],
				"after_lose": [
					{"who": "viktor", "text": "0,4 saniye geride kaldın. Kayda geçti. Tekrar gelebilirsin."},
				]},
		],
	},
	{
		"id": "b5", "title": "Zirve", "place": "Dünyanın çatısı",
		"intro": [
			{"who": "arda", "text": "Anahtarları tezgâha bıraktım. Bu ustayla işim bitti."},
			{"who": "selim", "text": "Geri al onları. O gece beni yolda tutan, ustanın sesiydi."},
			{"who": "arda", "text": "Abi? Sen... neredeydin?"},
			{"who": "selim", "text": "Uzakta. Kenji \"zarfı açtı\" deyince ilk uçağa bindim."},
			{"who": "selim", "text": "Kızacaksan ikimize kız. Susmayı ben seçtim. Şimdi Zirve'yi geç, ben de konuşayım."},
		],
		"boss": {"who": "levent", "name": "Levent", "nick": "Zirve", "car": "zirve", "style": 4,
			"helmet": Color(0.80, 0.62, 0.15), "suit": Color(0.02, 0.02, 0.02), "accent": Color(0.95, 0.95, 0.92),
			"text": "Efsanenin sahibi. O geceki kupayı hâlâ kutusundan çıkarmadı."},
		"events": [
			{"id": "b5_1", "title": "Gökdelen Vadisi", "track": "metropol", "mode": "klasik", "laps": 3, "rivals": 3, "target": 1,
				"weather": "acik", "tod": "gunduz", "traffic": true, "money": 9000, "xp": 360,
				"brief": "Son basamağa giden yol: birinci ol.",
				"before": [
					{"who": "selim", "text": "Kalabalıkta nefesini tut demiyorum. Tam tersi: nefes al."},
					{"who": "arda", "text": "Koçluğa hızlı başladın."},
					{"who": "selim", "text": "Üç yıl biriktirdim."},
				],
				"after_win": [
					{"who": "anons", "text": "Aksoy kazandı! Tribünde bir Aksoy daha görüldü, doğru mu?"},
					{"who": "selim", "text": "Yanlış. Ben tribünde değil, pit duvarındayım."},
				],
				"after_lose": [
					{"who": "selim", "text": "Köprüde ortada kalma. Ya sağ ya sol, karar ver."},
				]},
			{"id": "b5_2", "title": "Saatin Son Sözü", "track": "kiyi_ringi", "mode": "zaman", "laps": 3, "rivals": 0, "target": 136,
				"weather": "acik", "tod": "gece", "traffic": false, "money": 9500, "xp": 380,
				"brief": "Üç turu 136 saniyede bitir.",
				"before": [
					{"who": "viktor", "text": "Hakemliğe döndüm. Fişi de kurula ben götüreceğim, sen hazır deyince."},
					{"who": "arda", "text": "Önce pistte hak edeyim."},
				],
				"after_win": [
					{"who": "viktor", "text": "Süre geçerli. İki kere baktım."},
				],
				"after_lose": [
					{"who": "viktor", "text": "1,2 saniye fazla. Üçüncü turda lastiklerini yormuşsun."},
				]},
			{"id": "b5_3", "title": "Kızıl Gösteri", "track": "kanyon", "mode": "drift", "laps": 2, "rivals": 0, "target": 20000,
				"weather": "acik", "tod": "aksam", "traffic": false, "money": 10000, "xp": 390,
				"brief": "Sponsorların son şartı: 20000 drift puanı.",
				"before": [
					{"who": "kenji", "text": "Geldim. Bu kanyona güzel bir cümle lazım."},
					{"who": "arda", "text": "Uzun olacak."},
				],
				"after_win": [
					{"who": "kenji", "text": "Noktayı bu sefer doğru yere koydun."},
				],
				"after_lose": [
					{"who": "kenji", "text": "Cümle yarıda kaldı. Baştan al."},
				]},
			{"id": "b5_4", "title": "Beş Efsane", "track": "anadolu", "mode": "eleme", "laps": 3, "rivals": 3, "target": 1,
				"weather": "yagmur", "tod": "aksam", "traffic": false, "money": 10500, "xp": 400,
				"brief": "Eski rakipler pistte. Sona sen kal.",
				"before": [
					{"who": "nevzat", "text": "Aynalarını istemiyorum. Seni elemek istiyorum."},
					{"who": "tuna", "text": "Ben de."},
					{"who": "arda", "text": "Sıraya girin. Bana akıl veren zaten çok."},
				],
				"after_win": [
					{"who": "nevzat", "text": "Abine söyle: ona \"sattı\" dedim, özür borçluyum."},
					{"who": "selim", "text": "Duydum. Faiziyle alırım."},
				],
				"after_lose": [
					{"who": "selim", "text": "Gölge'yi aynada ara. Görmüyorsan tam arkandadır."},
				]},
			{"id": "b5_5", "title": "Metropol Kaçışı", "track": "metropol", "mode": "kacak", "laps": 3, "rivals": 0, "target": 135,
				"weather": "sis", "tod": "gece", "traffic": true, "money": 11000, "xp": 420,
				"brief": "İzin yanlış caddeye yazılmış. 135 saniye yakalanma.",
				"before": [
					{"who": "selim", "text": "Kurul izni yanlış caddeye yazmış. Yakalanırsan yarına yetişemeyiz."},
					{"who": "arda", "text": "Bu turun kâğıt işlerini kim yapıyor?"},
					{"who": "selim", "text": "Listeye giremeyen biri."},
				],
				"after_win": [
					{"who": "arda", "text": "Sis iyi arkadaşmış."},
					{"who": "selim", "text": "Üç yıl ben de öyle sandım. Değilmiş."},
				],
				"after_lose": [
					{"who": "selim", "text": "Komiser dinledi, inandı, yine de ceza yazdı. Haklıydı."},
				]},
			{"id": "b5_6", "title": "Ev Yolu", "track": "bogaz", "mode": "hiz", "laps": 2, "rivals": 0, "target": 1350,
				"weather": "acik", "tod": "gunduz", "traffic": true, "money": 12000, "xp": 450,
				"brief": "Alp'e gitmeden son rakam: toplam hız 1350.",
				"before": [
					{"who": "rifat", "text": "Kovmadan önce frenlerine bakayım. Parça yeni, faturası cebimde."},
					{"who": "arda", "text": "Bak usta. Ben de yanında bakacağım."},
					{"who": "rifat", "text": "Bakacaksın tabii. Artık öğrenme vaktin."},
				],
				"after_win": [
					{"who": "rifat", "text": "Frenler tuttu, rakam tuttu. Yarın Alp."},
					{"who": "arda", "text": "Sen de geliyorsun. Telsizde yine sen ol."},
				],
				"after_lose": [
					{"who": "rifat", "text": "Araba hazır. Acele eden sensin."},
				]},
			{"id": "b5_7", "title": "Zirve Düellosu", "track": "alp", "mode": "klasik", "laps": 3, "rivals": 1, "target": 1,
				"weather": "kar", "tod": "gunduz", "traffic": false, "money": 30000, "xp": 600,
				"brief": "Abinin yarım kalan virajı. Levent'i geç, listeyi bitir.",
				"before": [
					{"who": "levent", "text": "O gece kazanmadım. Önümdeki yavaşladı. Kupa hâlâ kutusunda."},
					{"who": "arda", "text": "Bu sefer kimse yavaşlamayacak."},
					{"who": "levent", "text": "Güzel. Üç yıldır bunu bekliyorum."},
					{"who": "rifat", "text": "Frenler yeni. İster bas ister basma, ben buradayım."},
				],
				"after_win": [
					{"who": "anons", "text": "Efsaneler Listesi'nin yeni birincisi: Arda Aksoy!"},
					{"who": "levent", "text": "Bu kupa üç yıldır kutuda. Abine ver, gecikmiş emanet."},
					{"who": "rifat", "text": "Kurula her şeyi anlattım. Dükkâna bir yıl yarış arabası yasağı. Hak ettim."},
					{"who": "selim", "text": "Nyro senin. Ben arka koltuğa razıyım."},
					{"who": "arda", "text": "Nyro'da arka koltuk yok abi. Sökeli çok oldu."},
				],
				"after_lose": [
					{"who": "levent", "text": "Abinin yavaşladığı yere kadar geldin. Gerisi sende."},
					{"who": "selim", "text": "Son virajda gözün çıkışta olsun."},
				]},
		],
	},
]

const CHASE := {
	"kacak": [
		{"id": "kacak_01", "title": "Boş Kasa", "track": "konteyner", "weather": "yagmur", "tod": "gece", "heat": 1, "seconds": 60, "goal": "kac", "goal_n": 0,
			"money": 1500, "xp": 120,
			"brief": "Hırsızlıkla suçlandın. Polisi atlat, izini kaybettir.",
			"before": [
				{"who": "emre", "text": "Kasayı mühürlü aldım, mühürlü verdim. İçi boş çıktı, adım hırsız çıktı."},
				{"who": "cem", "text": "Güvenlik müdürü Sarp şikâyeti yazdı bile. Elli eski altın sikke diyor."},
				{"who": "emre", "text": "Bu kadar hızlı yazdıysa kalemi hazırmış."},
				{"who": "cem", "text": "Şimdi düşünme. Mavi ışıklar rıhtıma girdi."},
			],
			"after_win": [
				{"who": "emre", "text": "Kurtuldum. Ama kaçınca daha suçlu göründüm."},
				{"who": "cem", "text": "O yüzden kanıt lazım. Teslim fişin nerede?"},
			],
			"after_lose": [
				{"who": "cem", "text": "Yakalandın say. Baştan: vinçlerin arasından git."},
			]},
		{"id": "kacak_02", "title": "Teslim Fişi", "track": "halic", "weather": "acik", "tod": "aksam", "heat": 1, "seconds": 70, "goal": "kac", "goal_n": 0,
			"money": 1800, "xp": 130,
			"brief": "Evdeki teslim fişini al, polisi atlat.",
			"before": [
				{"who": "emre", "text": "Fiş torpidoda değil, evdeki montun cebindeymiş."},
				{"who": "cem", "text": "Ev Haliç tarafında. Kapıda ekip olabilir."},
				{"who": "emre", "text": "Montu alıp çıkacağım. Hava da serinledi zaten."},
			],
			"after_win": [
				{"who": "emre", "text": "Fiş bende. Mühür numarası yazıyor: 4417."},
				{"who": "cem", "text": "Güzel. Şikâyetteki numarayı bir öğrensek."},
			],
			"after_lose": [
				{"who": "cem", "text": "Ekip sokağın başındaydı. Arka yoldan dene."},
			]},
		{"id": "kacak_03", "title": "Yardım Eli", "track": "bogaz", "weather": "acik", "tod": "gece", "heat": 2, "seconds": 75, "goal": "odul", "goal_n": 3000,
			"money": 2200, "xp": 140,
			"brief": "Cem'den yol kayıtlarını al, 3.000 kelle ödülüyle kaç.",
			"before": [
				{"who": "cem", "text": "Şirketteki rota kayıtlarını kopyaladım. Köprü çıkışında vereceğim."},
				{"who": "emre", "text": "Seni de yakmayayım."},
				{"who": "cem", "text": "Yakacak olsan vardiyamı alırken yakardın."},
			],
			"after_win": [
				{"who": "emre", "text": "Kayıt bende. Kasa depoda on dakika fazla beklemiş, ben gelmeden önce."},
				{"who": "emre", "text": "Yolda bakım ekibi vardı, yavaşladım. Az kalsın yakalıyorlardı."},
			],
			"after_lose": [
				{"who": "emre", "text": "Köprüde sıkıştım. Şeridi erken seçmeliyim."},
			]},
		{"id": "kacak_04", "title": "Sisli Ova", "track": "ova", "weather": "sis", "tod": "aksam", "heat": 2, "seconds": 80, "goal": "patlat", "goal_n": 1,
			"money": 2600, "xp": 150,
			"brief": "Mühür fotoğrafı için depoya git. Yolunu kesen bir polis aracını patlat, sonra kaç.",
			"before": [
				{"who": "emre", "text": "Sarp'ın firmasının Trakya'da küçük bir deposu var."},
				{"who": "cem", "text": "Ne arıyorsun orada?"},
				{"who": "emre", "text": "Aynı kasadan bir tane daha. Boş olanın ikizi."},
			],
			"after_win": [
				{"who": "emre", "text": "Buldum. İkinci kasa burada, mühür yeri kazınmış."},
				{"who": "cem", "text": "Demek kasalar değiştirilmiş."},
			],
			"after_lose": [
				{"who": "cem", "text": "Sis iki tarafı da kör eder. Farları kıs, yolu dinle."},
			]},
		{"id": "kacak_05", "title": "Yayla Tanığı", "track": "yayla", "weather": "yagmur", "tod": "gece", "heat": 2, "seconds": 90, "goal": "odul", "goal_n": 6000,
			"money": 3000, "xp": 160,
			"brief": "Eski depo bekçisinin notunu al, 6.000 kelle ödülüyle kaç.",
			"before": [
				{"who": "cem", "text": "Emekli bekçi Hasan Amca yaylada. O gece kasayı saymış."},
				{"who": "emre", "text": "Telefonu yok mu?"},
				{"who": "cem", "text": "Var. Çekmiyor. Keyfi de yok zaten."},
			],
			"after_win": [
				{"who": "emre", "text": "Notu aldım. Teslimden önce mühür 4471'miş. Benim fişimde 4417."},
				{"who": "cem", "text": "Yani sana başka kasa vermişler."},
			],
			"after_lose": [
				{"who": "emre", "text": "Yaylada çamur, arkada siren. Viraja yavaş girip hızlı çıkacağım."},
			]},
		{"id": "kacak_06", "title": "Boş Sandıklar", "track": "peribacalari", "weather": "acik", "tod": "aksam", "heat": 3, "seconds": 90, "goal": "patlat", "goal_n": 2,
			"money": 3600, "xp": 180,
			"brief": "Alıcının buluşma yerini gör. İki polis aracını patlat, sonra kaç.",
			"before": [
				{"who": "emre", "text": "Sikkeler Kapadokya'da el değiştirecekmiş. Fotoğraf çekip döneceğim."},
				{"who": "cem", "text": "Polise versek?"},
				{"who": "emre", "text": "Beni arıyorlar Cem. Önce inanacakları bir şey lazım."},
			],
			"after_win": [
				{"who": "emre", "text": "Alıcıyı bekleyen araç Sarp'ın. Plakası karede."},
				{"who": "cem", "text": "Bu artık bir şey."},
			],
			"after_lose": [
				{"who": "cem", "text": "Peri bacaları güzel ama saklanmaya yetmiyor."},
			]},
		{"id": "kacak_07", "title": "Peşimdeki Siyahlar", "track": "toros", "weather": "sis", "tod": "gece", "heat": 3, "seconds": 85, "goal": "kac", "goal_n": 0,
			"money": 4200, "xp": 200,
			"brief": "Hem ekipten hem siyah araçlardan kurtul. Polisi atlat.",
			"before": [
				{"who": "emre", "text": "Arkamda polis var. Onun arkasında da plakasız iki siyah araba."},
				{"who": "cem", "text": "Siyahlar polis değil. Kayıtları istiyorlar."},
				{"who": "emre", "text": "Sıraya girsinler."},
			],
			"after_win": [
				{"who": "emre", "text": "Atlattım. Devriyedeki komiser siyahları görünce onlara döndü."},
				{"who": "cem", "text": "İlk kez biri seni bırakıp onlara bakıyor."},
			],
			"after_lose": [
				{"who": "emre", "text": "Sisin içinde köşeye sıkıştırdılar. Aralarındaki boşluğu kollayacağım."},
			]},
		{"id": "kacak_08", "title": "Zarf", "track": "ege", "weather": "acik", "tod": "gunduz", "heat": 3, "seconds": 85, "goal": "odul", "goal_n": 10000,
			"money": 5000, "xp": 220,
			"brief": "Kanıtın kopyasını komiser için çay ocağına bırak, 10.000 kelle ödülüyle kaç.",
			"before": [
				{"who": "cem", "text": "Komisere mi göndereceksin? Seni kovalayan adama?"},
				{"who": "emre", "text": "Sisin içinde yanımdan geçip siyahların önünü kesen adama."},
				{"who": "cem", "text": "Umarım o da sana güveniyordur."},
			],
			"after_win": [
				{"who": "emre", "text": "Zarf çay ocağında. Üstüne \"4417\" yazdım."},
			],
			"after_lose": [
				{"who": "cem", "text": "Ocağa varamadan çevirdiler. Sahil yolunu dene."},
			]},
		{"id": "kacak_09", "title": "Açık Kanal", "track": "kiyi_ringi", "weather": "acik", "tod": "gece", "heat": 4, "seconds": 90, "goal": "kac", "goal_n": 0,
			"money": 6200, "xp": 260,
			"brief": "Kıyı yolunda komiserle konuş, sonra helikopterden de kurtul.",
			"before": [
				{"who": "yalcin", "text": "Emre, teslim ol. Sana söz, dinleyeceğim."},
				{"who": "emre", "text": "Dinleyin o zaman. Teslim olursam kapı kayıtları yarın silinir."},
				{"who": "yalcin", "text": "Yakalama kararını ben kaldıramam. Gören ekip peşine düşer."},
				{"who": "emre", "text": "O zaman anlaştık: siz kovalayın, ben kanıtı toplayayım."},
			],
			"after_win": [
				{"who": "yalcin", "text": "İyi sürüyorsun. Kayıtları üç gecede getir. Savcıyı ben hazırlarım."},
				{"who": "emre", "text": "Söz mü?"},
				{"who": "yalcin", "text": "Söz."},
			],
			"after_lose": [
				{"who": "emre", "text": "Yakalandım say. Kanıt olmadan hiçbir söz yetmez."},
			]},
		{"id": "kacak_10", "title": "Kargo Saati", "track": "pist34", "weather": "sis", "tod": "gece", "heat": 4, "seconds": 95, "goal": "patlat", "goal_n": 3,
			"money": 7500, "xp": 300,
			"brief": "Uçağa yüklenen kasayı görüntüle. Üç polis aracını patlat, sonra kaç.",
			"before": [
				{"who": "cem", "text": "Sikkeler bu gece kargoyla yurt dışına. Kasa mühürlü, kâğıtlar temiz."},
				{"who": "emre", "text": "Kâğıdı Sarp hazırladıysa fazla temizdir."},
				{"who": "cem", "text": "Havaalanı ekibi de seni arıyor. Dikkat."},
			],
			"after_win": [
				{"who": "emre", "text": "Kasanın yükleme görüntüsü bende. Yanında imza atan da Sarp."},
			],
			"after_lose": [
				{"who": "cem", "text": "Pistte sis var ama siren sesi net. Bir daha."},
			]},
		{"id": "kacak_11", "title": "Aynı Rıhtım", "track": "konteyner", "weather": "yagmur", "tod": "gece", "heat": 4, "seconds": 95, "goal": "odul", "goal_n": 18000,
			"money": 9000, "xp": 340,
			"brief": "Depodan kapı kayıtlarını al, 18.000 kelle ödülüyle kaç.",
			"before": [
				{"who": "emre", "text": "Her şey burada başladı. Kapı kayıt kutusu hâlâ depoda."},
				{"who": "yalcin", "text": "Kapıdayım. Resmen seni görmedim. Ekiplerin de haberi yok."},
				{"who": "emre", "text": "Ben de gizlice girmiyorum. Kendi vardiya kartımla giriyorum."},
			],
			"after_win": [
				{"who": "emre", "text": "Kayıtlar bende. Sarp kasaları 21.14'te değiştirmiş."},
				{"who": "yalcin", "text": "Sabah savcıya. Köprüden geç, orada seni karşılayacağım."},
			],
			"after_lose": [
				{"who": "yalcin", "text": "Ekipler senden önce davrandı. Yeniden; vinçlerin solundan."},
			]},
		{"id": "kacak_12", "title": "Gün Doğarken", "track": "bogaz", "weather": "acik", "tod": "gunduz", "heat": 5, "seconds": 105, "goal": "kac", "goal_n": 0,
			"money": 12000, "xp": 450,
			"brief": "Son teslimat: kayıtları adliyeye götür. En yüksek aranmadan kurtul.",
			"before": [
				{"who": "yalcin", "text": "Yakalama kararı saat dokuza kadar geçerli. O saate dek her ekip peşinde."},
				{"who": "emre", "text": "Siz?"},
				{"who": "yalcin", "text": "Ben Sarp'ın peşindeyim. Sen teslimatını yap."},
				{"who": "cem", "text": "Kuryelik tarihinin en pahalı paketi. Üstüne \"dikkat, kırılır\" yazsaydık."},
			],
			"after_win": [
				{"who": "emre", "text": "Teslim edildi. İmza alır mıyım?"},
				{"who": "yalcin", "text": "Sarp durdu, sikkeler yedek lastiğin yerinde. İmzayı hak ettin."},
				{"who": "emre", "text": "Komiserim, ehliyetim..."},
				{"who": "yalcin", "text": "Hız cezalarını sonra konuşuruz. Çay benden."},
				{"who": "cem", "text": "Müze sikkeleri aldı. Sana da sponsorlu yarış teklifi var. Kurye değil, sürücü olarak."},
			],
			"after_lose": [
				{"who": "yalcin", "text": "Yarı yolda çevirdiler. Karar kalkmadan bir daha dene."},
			]},
	],
	"polis": [
		{"id": "polis_01", "title": "Liman İhbarı", "track": "konteyner", "weather": "yagmur", "tod": "gece", "heat": 1, "targets": 1, "seconds": 90,
			"money": 1500, "xp": 120,
			"brief": "Limandan hızla çıkan aracı durdur.",
			"before": [
				{"who": "merkez", "text": "Ekip 7, liman deposunda hırsızlık. Şüpheli bir kurye, adı Emre."},
				{"who": "yalcin", "text": "Kayıp ne?"},
				{"who": "merkez", "text": "Elli eski altın sikke. Müzeye gidecekmiş."},
				{"who": "yalcin", "text": "Anlaşıldı. Yol ıslak, kimsenin burnu kanamasın."},
			],
			"after_win": [
				{"who": "yalcin", "text": "Durdurdum. Sürücü depo işçisi; korkup kaçmış. Kurye öbür kapıdan çıkmış."},
				{"who": "merkez", "text": "İhbarı yapan Sarp Ergin, kuryeyi bizzat gördüğünü söylüyor."},
			],
			"after_lose": [
				{"who": "yalcin", "text": "Kaçtı. Acele etmeyelim, ama geç de kalmayalım."},
			]},
		{"id": "polis_02", "title": "Erken Gelen İhbar", "track": "halic", "weather": "acik", "tod": "aksam", "heat": 1, "targets": 1, "seconds": 90,
			"money": 1800, "xp": 130,
			"brief": "İhbar edilen sarı aracı durdur.",
			"before": [
				{"who": "merkez", "text": "İhbar: kurye Haliç'te, sarı arabayla."},
				{"who": "yalcin", "text": "Kaçta geldi ihbar?"},
				{"who": "merkez", "text": "19.40."},
				{"who": "yalcin", "text": "Kamerada 19.52'de görünüyor. İhbarcı falcı herhalde."},
			],
			"after_win": [
				{"who": "yalcin", "text": "Araç durdu. Sarı, ama taksi. Şoför çay ısmarlamak istiyor."},
				{"who": "merkez", "text": "Asıl araç yan sokaktan geçti, Komiserim."},
			],
			"after_lose": [
				{"who": "yalcin", "text": "Yine kaçtı. Şu on iki dakika aklıma takıldı."},
			]},
		{"id": "polis_03", "title": "Yavaşlayan Hırsız", "track": "bogaz", "weather": "acik", "tod": "gece", "heat": 2, "targets": 1, "seconds": 95,
			"money": 2200, "xp": 140,
			"brief": "Köprüdeki şüpheli aracı durdur.",
			"before": [
				{"who": "merkez", "text": "Kurye köprüde. Yanında bir suç ortağı olabilir."},
				{"who": "yalcin", "text": "Olabilir ile gözaltı olmaz. Önce konuşalım."},
			],
			"after_win": [
				{"who": "yalcin", "text": "Ortak dediğimiz yokmuş; durdurduğumuz araç da yem."},
				{"who": "yalcin", "text": "Ama gördün mü? Kurye yol işçilerini görünce fren yaptı."},
				{"who": "merkez", "text": "Yani?"},
				{"who": "yalcin", "text": "Yani şu: telaşlı hırsız işçi için yavaşlamaz."},
			],
			"after_lose": [
				{"who": "yalcin", "text": "Kaçtı. Yol işçilerinin yanında yavaşlaması tuhaf."},
			]},
		{"id": "polis_04", "title": "Saatler Tutmuyor", "track": "ova", "weather": "sis", "tod": "aksam", "heat": 2, "targets": 1, "seconds": 100,
			"money": 2600, "xp": 150,
			"brief": "Ovada kaçan aracı durdur.",
			"before": [
				{"who": "merkez", "text": "Kurye Trakya yönünde. İhbar 18.05."},
				{"who": "yalcin", "text": "Gişe kamerası onu 18.15'te görmüş. Yine erken."},
				{"who": "merkez", "text": "Biri kuryeyi takip ediyor olmalı."},
				{"who": "yalcin", "text": "Takip eden niye bizi arıyor da karşısına çıkmıyor?"},
			],
			"after_win": [
				{"who": "yalcin", "text": "Durdurduğum araç firmanın minibüsü. Şoför \"kuryeyi izle dediler\" diyor."},
				{"who": "merkez", "text": "Kim demiş?"},
				{"who": "yalcin", "text": "Güvenlik müdürü. Yani şikâyetçimiz."},
			],
			"after_lose": [
				{"who": "yalcin", "text": "Siste kayboldu. Yarın o minibüsün sahibini soralım."},
			]},
		{"id": "polis_05", "title": "4471", "track": "yayla", "weather": "yagmur", "tod": "gece", "heat": 2, "targets": 2, "seconds": 120,
			"money": 3000, "xp": 160,
			"brief": "Yaylada kuryeyi izleyen iki aracı durdur.",
			"before": [
				{"who": "yalcin", "text": "Şikâyet dosyasını okudum. Mühür numarası 4471 yazıyor."},
				{"who": "merkez", "text": "Ne var bunda?"},
				{"who": "yalcin", "text": "Kuryenin şirkete yolladığı teslim kaydında 4417. Biri kasayı karıştırmış. Ya da değiştirmiş."},
			],
			"after_win": [
				{"who": "yalcin", "text": "İki araç da durdu. İkisi de Sarp'ın firmasından."},
				{"who": "yalcin", "text": "Bagajlarında telsiz var, bizim frekansa ayarlı."},
			],
			"after_lose": [
				{"who": "yalcin", "text": "Kaçtılar. Plakaları aldım, o da bir şey."},
			]},
		{"id": "polis_06", "title": "Şikâyetçinin Dosyası", "track": "peribacalari", "weather": "acik", "tod": "aksam", "heat": 3, "targets": 2, "seconds": 120,
			"money": 3600, "xp": 180,
			"brief": "Kapadokya'da iki şüpheli aracı durdur.",
			"before": [
				{"who": "yalcin", "text": "Sarp Ergin üç yılda dört kayıp bildirmiş. Dördünde de suçlu bir çalışan."},
				{"who": "merkez", "text": "Şanssız adam."},
				{"who": "yalcin", "text": "Şanssız olan çalışanları."},
			],
			"after_win": [
				{"who": "merkez", "text": "Amir soruyor: kurye nerede, niye başka araçları durduruyorsun?"},
				{"who": "yalcin", "text": "Söyle, hırsızı arıyorum. Kurye olduğuna artık emin değilim."},
			],
			"after_lose": [
				{"who": "merkez", "text": "Araçlar kaçtı. Amir rapor istiyor."},
				{"who": "yalcin", "text": "Yazarız. Uzun yazarız ki okumasın."},
			]},
		{"id": "polis_07", "title": "Plakasız", "track": "toros", "weather": "sis", "tod": "gece", "heat": 3, "targets": 2, "seconds": 130,
			"money": 4200, "xp": 200,
			"brief": "Kuryeyi sıkıştıran plakasız araçları durdur.",
			"before": [
				{"who": "yalcin", "text": "Merkez, kuryenin peşinde bizden başka iki araç var. Plakaları yok."},
				{"who": "merkez", "text": "Öncelik kurye, Komiserim."},
				{"who": "yalcin", "text": "Öncelik yoldaki tehlike. Önce onlar."},
			],
			"after_win": [
				{"who": "yalcin", "text": "Durdurdum. Kurye dikiz aynasından baktı, sonra selektör yaptı."},
				{"who": "merkez", "text": "Teşekkür mü etti?"},
				{"who": "yalcin", "text": "Ya teşekkür ya uzun far. Teşekkür sayıyorum."},
			],
			"after_lose": [
				{"who": "yalcin", "text": "Siyahlar kaçtı. Kurye de. En azından kimse uçuruma bakmadı."},
			]},
		{"id": "polis_08", "title": "4417", "track": "ege", "weather": "acik", "tod": "gunduz", "heat": 3, "targets": 2, "seconds": 130,
			"money": 5000, "xp": 220,
			"brief": "Zarfın peşindeki iki aracı durdur.",
			"before": [
				{"who": "merkez", "text": "Biri aradı: çay ocağında size bir zarf varmış."},
				{"who": "yalcin", "text": "Benden başka kim biliyormuş?"},
				{"who": "merkez", "text": "Sarp Ergin'in ekibi de yolda."},
				{"who": "yalcin", "text": "Demek telsizimizi dinliyorlar. Bundan sonra çay siparişi bile şifreli."},
			],
			"after_win": [
				{"who": "yalcin", "text": "Zarf bende. Fiş, rota kaydı, ikinci kasanın fotoğrafı."},
				{"who": "yalcin", "text": "Emre, beni duyuyorsan: on iki gece olmasın bu iş. Konuşalım."},
			],
			"after_lose": [
				{"who": "yalcin", "text": "Zarfa onlar ulaştı. Neyse ki kurye kopya almayı biliyor."},
			]},
		{"id": "polis_09", "title": "Frekans", "track": "kiyi_ringi", "weather": "acik", "tod": "gece", "heat": 4, "targets": 2, "seconds": 130,
			"money": 6200, "xp": 260,
			"brief": "Konuşmayı dinleyen iki aracı durdur.",
			"before": [
				{"who": "yalcin", "text": "Kuryeyle konuşacağım. Telsizi açık bırak, bakalım kim geliyor."},
				{"who": "merkez", "text": "Yem siz misiniz?"},
				{"who": "yalcin", "text": "Komiserden yem olmaz demeyin, oluyor."},
			],
			"after_win": [
				{"who": "yalcin", "text": "Geldiler. İki araç, ikisi de firmadan. Ellerinde bizim konuşmanın dökümü."},
				{"who": "merkez", "text": "Savcılığa yazıyorum."},
			],
			"after_lose": [
				{"who": "yalcin", "text": "Kaçtılar. Dinlediklerini biliyoruz; bilmediklerini sansınlar."},
			]},
		{"id": "polis_10", "title": "Kalkıştan Önce", "track": "pist34", "weather": "sis", "tod": "gece", "heat": 4, "targets": 3, "seconds": 150,
			"money": 7500, "xp": 300,
			"brief": "Kargo aracını ve iki korumasını durdur.",
			"before": [
				{"who": "yalcin", "text": "Üç araç apronda. Sikkeler ortadakinde olabilir."},
				{"who": "merkez", "text": "Arama izni yirmi dakikaya çıkar."},
				{"who": "yalcin", "text": "Uçak on beş dakikaya kalkıyor. Araçları oyalayalım, kimse kimseye dokunmadan."},
			],
			"after_win": [
				{"who": "yalcin", "text": "Üçü de durdu. Kasa boş. Sarp son anda yer değiştirmiş."},
				{"who": "merkez", "text": "Kurye haklıymış."},
				{"who": "yalcin", "text": "Kurye başından beri haklıymış. Biz geç kaldık."},
			],
			"after_lose": [
				{"who": "yalcin", "text": "Araçlar çıktı. Uçak sis yüzünden beklemede, şansımız sürüyor."},
			]},
		{"id": "polis_11", "title": "Sarp'ın Konvoyu", "track": "konteyner", "weather": "yagmur", "tod": "gece", "heat": 4, "targets": 3, "seconds": 150,
			"money": 9000, "xp": 340,
			"brief": "Kayıtların peşine düşen konvoyu durdur.",
			"before": [
				{"who": "sarp", "text": "Komiser, bir hırsıza yardım ediyorsunuz. Kariyerinize yazık."},
				{"who": "yalcin", "text": "Kariyerim kendine bakar. Araçlarınızı kenara çekin."},
				{"who": "sarp", "text": "Yetişebilirseniz."},
			],
			"after_win": [
				{"who": "yalcin", "text": "Konvoy durdu. Sarp içinde değil; köprüye gidiyor."},
				{"who": "emre", "text": "Komiserim, ben de oradayım. İkimizin yolu aynı."},
			],
			"after_lose": [
				{"who": "yalcin", "text": "Konvoy dağıldı. Emre'ye ulaşmadan önlerini kesmeliyiz."},
			]},
		{"id": "polis_12", "title": "Son Köprü", "track": "bogaz", "weather": "acik", "tod": "gunduz", "heat": 5, "targets": 3, "seconds": 150,
			"money": 12000, "xp": 450,
			"brief": "Sarp'ı ve iki aracını köprüde durdur.",
			"before": [
				{"who": "merkez", "text": "Savcılık kayıtları bekliyor. Sarp üç araçla köprüde."},
				{"who": "yalcin", "text": "Emre adliyeye, biz Sarp'a. Kimsenin kılına zarar gelmeyecek."},
				{"who": "sarp", "text": "Elinizde bir fişle bir kurye var."},
				{"who": "yalcin", "text": "Bir de on iki gecelik uykusuzluk. Sağa çekin."},
			],
			"after_win": [
				{"who": "yalcin", "text": "Durdu. Sikkeler yedek lastiğin yerinde, elli tane, eksiksiz."},
				{"who": "emre", "text": "Kayıtlar teslim. Komiserim, ben şimdi neyim?"},
				{"who": "yalcin", "text": "Tanıksın. Hem de iyi süren bir tanık."},
				{"who": "merkez", "text": "Ekip 7, amir tebrik ediyor. Raporu yine uzun istiyor."},
			],
			"after_lose": [
				{"who": "yalcin", "text": "Kaçtı. Köprünün iki ucunu tutacağız, bir daha."},
			]},
	],
}
