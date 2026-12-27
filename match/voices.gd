class_name Voices
extends Node
## What the fighters and the TV studio say. Every phone makes its own choices here, so nothing
## in this file may ever reach the rules.
## A fighter only ever has the own voice. Lines of other people belong to the studio (CROWD), and
## only while nobody fights. A line is chosen only if it is over before its moment is; nobody
## speaks over another, and a line that comes too late is not said at all.

## `who` is 0 or 1 for a fighter, 2 for the studio.
signal said(text: String, who: int, seconds: float)
## For the timeline tool: every sound that starts, and every one that ends too early.
signal started(moment: StringName, clip: StringName, who: int, seconds: float)
signal stopped(clip: StringName, who: int)

## SHOUT: with a move. LINE: a remark in the fight. MAIN: between the fights; it waits for its turn.
enum Rank { SHOUT, LINE, SUPER, MAIN }

const CROWD: int = 2
## Recordings of real people and films are not free, so they are not in the repository: see
## docs/guide-voice-clips.md. A clip that is missing is a silent one with a subtitle.
const FOLDER: String = "res://assets/audio/memes/game/"
const GRUNT_FOLDER: String = "res://assets/audio/grunts/"
const MUSIC: String = "res://assets/audio/music/fight_loop.ogg"
const MUSIC_VOLUME: float = -6.0
## Leaves room, so that a line, a blow and the music together never distort.
const VOICE_VOLUME: float = -2.0
## Under a line the fight and the music get this much quieter, in decibels: down fast, back slowly.
const DUCK_FIGHT: float = 5.0
const DUCK_MUSIC: float = 6.0
const DUCK_HOLD: float = 0.35
## Between two lines, whoever says them.
const GAP: float = 0.12
## After a line in the fight there are only grunts for this long.
const QUIET: float = 2.5
const FADE: float = 0.1
## A Super or a power may repeat the last line after this long.
const AGAIN: float = 6.0
## The same line in the fight at most this often in a match; the words of a power have no limit.
const MOST: int = 3
const LOW_HEALTH: int = 250
## The special that is a cough: a sound of the mouth, so never together with his own words.
const CLOUD: StringName = &"Khaansi Cloud"
const SPECIALS: Array[int] = [Move.Id.SPECIAL, Move.Id.SPECIAL_FORWARD, Move.Id.SPECIAL_DOWN, Move.Id.SPECIAL_BACK, Move.Id.SPECIAL_CROWD]
## Basic attacks that cost a real effort.
const HEAVY: Array[int] = [Move.Id.PUNCH_3, Move.Id.KICK_2, Move.Id.DASH_PUNCH, Move.Id.DASH_KICK]

## What is said, for the subtitles.
const TEXTS: Dictionary[StringName, String] = {
	&"modi/bhaiyon_behnon": "Bhaiyon, behnon!",
	&"modi/chhappan_inch": "Chhappan inch!",
	&"modi/gale_milna": "Gale milna!",
	&"modi/oh_my_god": "Oh my God!",
	&"modi/nahin_hota_mitron": "Ye aise nahin hota, mitron!",
	&"modi/not_agree": "I am not agree with your analysis!",
	&"modi/ghar_mein_ghus_ke": "Ghar mein ghus ke maarenge!",
	&"modi/fakir_aadmi": "Hum to fakir aadmi hain!",
	&"modi/maza_nahin_aa_raha": "Maza nahin aa raha hai!",
	&"modi/takleef": "Is sajjan ko kya takleef hai, bhai?",
	&"modi/kya_scene_hai": "Waah! Kya scene hai!",
	&"modi/rona_band": "Aap log rona band kijiye!",
	&"modi/legal_tender": "Legal tender nahin rahenge!",
	&"modi/na_khaunga": "Na khaunga, na khane dunga!",
	&"modi/sab_changa": "Sab changa si!",
	&"modi/chhappan_seena": "Chhappan inch ka seena lagta hai!",
	&"modi/desh_nahin_jhukne": "Main desh nahin jhukne dunga!",
	&"modi/tejasvi_log": "Kitne tejasvi log hain hamare paas! Kitne shandaar vichar rakhte hain ji!",
	&"modi/tejasvi": "Tejasvi log hain hamare paas!",
	&"modi/jhola_leke": "Are hum to fakir aadmi hain, jhola leke chal padenge ji!",
	&"gandhi/daro_mat": "Daro mat, beta!",
	&"gandhi/satya_ki_raah": "Satya ki raah pe chalo!",
	&"gandhi/pahunch_jaunga": "Main pahunch jaunga!",
	&"gandhi/yaad_karna": "Us din mujhe yaad karna!",
	&"gandhi/ek_din_phasoge": "Ek din buri tarah phasoge!",
	&"gandhi/vaar_karne_do": "Unhein vaar karne do!",
	&"gandhi/nahin_beta_sach": "Nahin beta, sach hai!",
	&"gandhi/palat_kar_nahin": "Palat kar nahin maarenge!",
	&"gandhi/apni_raah": "Na hi apni raah chhodenge!",
	&"gandhi/jis_raah": "Jis raah pe tum chal rahe ho, beta...",
	&"gandhi/madad_karne": "Main to tumhari madad karne aaya hoon!",
	&"gandhi/teen_goliyon": "Mere vichaar teen goliyon se nahin marne wale!",
	&"gandhi/sach_bolo": "Beta, sach bolo aur sar utha ke jiyo!",
	&"gandhi/barson_pehle": "Bhai, mujhe to barson pehle maar diya tha!",
	&"gandhi/chemical_locha": "Mere vichaar kisi na kisi bheje mein chemical locha karte rahenge!",
	&"gandhi/kamzor_hoon": "Aise kaamon mein zara kamzor hoon main.",
	&"gandhi/chalta_hoon": "Chalta hoon. Koi mera intezaar kar raha hai.",
	&"rahul/namaskar": "Namaskar! Jai Hind!",
	&"rahul/kisi_cheez_se": "Kisi cheez se daro mat!",
	&"rahul/daro_mat": "Daro mat!",
	&"rahul/aloo_daalo": "Aloo daalo!",
	&"rahul/escape_velocity": "Escape velocity!",
	&"rahul/nikal_jaayenge": "To aap nikal jaayenge!",
	&"rahul/sona_niklega": "Us side se sona niklega!",
	&"rahul/sorry": "Sorry, sorry!",
	&"rahul/maar_dijiye": "Ek baar maar dijiye!",
	&"rahul/maza_aaya": "Maza aaya!",
	&"rahul/kya_baat": "Kya baat boli!",
	&"rahul/darr_lagta": "Thoda sa darr lagta hai!",
	&"rahul/sardi": "Main sardi se darta nahin hoon!",
	&"rahul/maza_aa_gaya": "Maza aa gaya! Maza aa gaya!",
	&"rahul/disturbance": "Aapko itni disturbance kyon ho rahi hai?",
	&"rahul/khatam_tata": "Bye bye! Tata! Goodbye! Gaya!",
	&"rahul/khatam_kahani": "Khatam kahaani! Goodbye! Thank you!",
	&"rahul/aloo_sona": "Is side se aloo ghusega, us side se sona niklega!",
	&"rahul/dukaan": "Nafrat ke bazaar mein mohabbat ki dukaan khol raha hoon!",
	&"rahul/jalebi": "Maine apni zindagi mein sabse achhi jalebi aaj khaai hai!",
	&"rahul/sweater": "To kya aap chahte ho main sweater pehen loon?",
	&"rahul/sorry_sorry": "Sorry, sorry, sorry, sorry, sorry!",
	&"kejriwal/karo_na_bhai": "To karo na, bhai!",
	&"kejriwal/ziddi": "Ziddi bahut hai!",
	&"kejriwal/thodi_khaansi": "Thodi si khaansi!",
	&"kejriwal/karo_phir": "Karo phir!",
	&"kejriwal/bijli_muft": "Bijli muft kar di!",
	&"kejriwal/galat_kya": "To ismein main galat kya kar raha hoon?",
	&"kejriwal/pareshaan": "Pareshaan ho gaye hum log!",
	&"kejriwal/power_hai": "Hamari power hai!",
	&"kejriwal/kar_na": "To kar na!",
	&"kejriwal/gaayab": "Kejriwal gaayab ho gaya!",
	&"kejriwal/bhaagte_kyon": "Ghabraate kyon ho? Bhaagte kyon ho?",
	&"kejriwal/jaana_padega": "Are, jaana padega yaar!",
	&"kejriwal/aam_log": "Hum to aam log hain!",
	&"kejriwal/mil_jul": "Saare mil-jul ke khaate hain!",
	&"kejriwal/shaant": "Thoda sa agar shaant ho jaayen, to achha rahega!",
	&"kejriwal/daaru_nahin": "Daaru ka nahin, dawa ka!",
	&"kejriwal/humne_kar_diya": "Aaj humne kar diya!",
	&"kejriwal/gazab": "Gazab hi ho gaya! Adbhut!",
	&"kejriwal/dilli_walon": "Dilli walon, gazab kar diya aap logon ne!",
	&"kejriwal/dawa_daaru": "Aapke dawa-daaru ka intezaam kar diya!",
	&"kejriwal/love_too": "I love you too!",
	&"kejriwal/thodi_kami": "Thodi si kami chhod di!",
	&"kejriwal/kahan_se_kahan": "Kahan se kahan aa gaye!",
	&"mamata/street_fighter": "Aur hum to ek street fighter hoon!",
	&"mamata/khela_hobe": "Khela hobe!",
	&"mamata/khela_hobe_2": "Khela hobe! Khela hobe!",
	&"mamata/catch_me": "Catch me if you can!",
	&"mamata/cholbe_na": "Cholbe na!",
	&"mamata/chai_na": "Chai na!",
	&"mamata/this_is_wrong": "This is wrong!",
	&"mamata/dont_care": "I don't care!",
	&"mamata/durbol_noi": "Ami durbol noi!",
	&"mamata/kichhutei_na": "Kichhutei na!",
	&"mamata/dadagiri": "Dadagiri nahin chalega!",
	&"mamata/boshun": "Boshun to! Boshun!",
	&"mamata/jitbe_ghenchu": "Jitbe na! Ghenchu hobe!",
	&"mamata/thanda_cool": "Thanda thanda, cool cool!",
	&"mamata/chhi_chhi": "Tora joto bolbi, toto khushi hobo ami!",
	&"mamata/hamba": "Hamba hamba! Ramba ramba! Kamba kamba! Dumba dumba! Bumba bumba!",
	&"mamata/himmat": "Jiske paas himmat hai ladne ke liye, wo kabhi darta nahin hai!",
	&"mamata/takraega": "Lekin humko koi takraega, to wo choor-choor ho jayega!",
	&"mamata/royal_tiger": "Royal Bengal Tiger-er moto banchbo!",
	&"mamata/didi_tiger": "Didi walks just like a Royal Bengal Tiger!",
	&"mamata/hindi": "Hamara Hindi itna achha nahin hai!",
	&"mamata/seekh": "Lekin main bolte bolte seekh jaungi!",
	&"mamata/shobha": "Uska beizzat karna aapko shobha nahin deta!",
	&"common/abhi_maza": "Abhi maza aayega na, bhidu!",
	&"common/khel_khatam": "Khel khatam, beta!",
	&"common/aayein": "Aayein?",
	&"common/jo_dar_gaya": "Jo dar gaya, samjho mar gaya!",
}

## How long a missing clip stays silent, in seconds, so that every moment keeps its rhythm.
const SECONDS: Dictionary[StringName, float] = {
	&"modi/bhaiyon_behnon": 0.94,
	&"modi/chhappan_inch": 0.82,
	&"modi/gale_milna": 0.73,
	&"modi/oh_my_god": 0.88,
	&"modi/nahin_hota_mitron": 1.26,
	&"modi/not_agree": 1.50,
	&"modi/ghar_mein_ghus_ke": 1.60,
	&"modi/fakir_aadmi": 1.65,
	&"modi/maza_nahin_aa_raha": 1.92,
	&"modi/takleef": 1.94,
	&"modi/kya_scene_hai": 1.32,
	&"modi/rona_band": 1.70,
	&"modi/legal_tender": 2.80,
	&"modi/na_khaunga": 2.33,
	&"modi/sab_changa": 2.32,
	&"modi/chhappan_seena": 2.46,
	&"modi/desh_nahin_jhukne": 2.62,
	&"modi/tejasvi_log": 4.29,
	&"modi/tejasvi": 1.72,
	&"modi/jhola_leke": 3.85,
	&"gandhi/daro_mat": 0.96,
	&"gandhi/satya_ki_raah": 1.52,
	&"gandhi/pahunch_jaunga": 1.11,
	&"gandhi/yaad_karna": 1.26,
	&"gandhi/ek_din_phasoge": 1.64,
	&"gandhi/vaar_karne_do": 1.08,
	&"gandhi/nahin_beta_sach": 1.12,
	&"gandhi/palat_kar_nahin": 1.25,
	&"gandhi/apni_raah": 1.70,
	&"gandhi/jis_raah": 1.85,
	&"gandhi/madad_karne": 2.06,
	&"gandhi/teen_goliyon": 2.75,
	&"gandhi/sach_bolo": 2.63,
	&"gandhi/barson_pehle": 2.00,
	&"gandhi/chemical_locha": 4.33,
	&"gandhi/kamzor_hoon": 1.96,
	&"gandhi/chalta_hoon": 2.90,
	&"rahul/namaskar": 1.33,
	&"rahul/kisi_cheez_se": 1.47,
	&"rahul/daro_mat": 1.07,
	&"rahul/aloo_daalo": 0.67,
	&"rahul/escape_velocity": 1.08,
	&"rahul/nikal_jaayenge": 0.82,
	&"rahul/sona_niklega": 1.35,
	&"rahul/sorry": 0.96,
	&"rahul/maar_dijiye": 0.96,
	&"rahul/maza_aaya": 0.41,
	&"rahul/kya_baat": 1.10,
	&"rahul/darr_lagta": 0.99,
	&"rahul/sardi": 1.13,
	&"rahul/maza_aa_gaya": 1.70,
	&"rahul/disturbance": 1.59,
	&"rahul/khatam_tata": 2.77,
	&"rahul/khatam_kahani": 2.25,
	&"rahul/aloo_sona": 2.89,
	&"rahul/dukaan": 3.48,
	&"rahul/jalebi": 3.46,
	&"rahul/sweater": 1.47,
	&"rahul/sorry_sorry": 3.26,
	&"kejriwal/karo_na_bhai": 1.05,
	&"kejriwal/ziddi": 0.98,
	&"kejriwal/thodi_khaansi": 0.96,
	&"kejriwal/karo_phir": 0.73,
	&"kejriwal/bijli_muft": 1.11,
	&"kejriwal/galat_kya": 1.07,
	&"kejriwal/pareshaan": 1.02,
	&"kejriwal/power_hai": 0.66,
	&"kejriwal/kar_na": 0.96,
	&"kejriwal/gaayab": 1.27,
	&"kejriwal/bhaagte_kyon": 1.35,
	&"kejriwal/jaana_padega": 0.98,
	&"kejriwal/aam_log": 1.21,
	&"kejriwal/mil_jul": 1.69,
	&"kejriwal/shaant": 1.87,
	&"kejriwal/daaru_nahin": 1.30,
	&"kejriwal/humne_kar_diya": 0.83,
	&"kejriwal/gazab": 1.60,
	&"kejriwal/dilli_walon": 3.05,
	&"kejriwal/dawa_daaru": 2.57,
	&"kejriwal/love_too": 1.34,
	&"kejriwal/thodi_kami": 1.15,
	&"kejriwal/kahan_se_kahan": 1.90,
	&"mamata/street_fighter": 1.61,
	&"mamata/khela_hobe": 0.78,
	&"mamata/khela_hobe_2": 1.33,
	&"mamata/catch_me": 1.69,
	&"mamata/cholbe_na": 0.48,
	&"mamata/chai_na": 0.64,
	&"mamata/this_is_wrong": 0.64,
	&"mamata/dont_care": 1.28,
	&"mamata/durbol_noi": 0.87,
	&"mamata/kichhutei_na": 1.15,
	&"mamata/dadagiri": 1.40,
	&"mamata/boshun": 1.07,
	&"mamata/jitbe_ghenchu": 1.54,
	&"mamata/thanda_cool": 1.44,
	&"mamata/chhi_chhi": 1.92,
	&"mamata/hamba": 4.51,
	&"mamata/himmat": 3.05,
	&"mamata/takraega": 3.05,
	&"mamata/royal_tiger": 2.53,
	&"mamata/didi_tiger": 3.81,
	&"mamata/hindi": 2.19,
	&"mamata/seekh": 3.11,
	&"mamata/shobha": 2.46,
	&"common/abhi_maza": 2.13,
	&"common/khel_khatam": 2.80,
	&"common/aayein": 0.54,
	&"common/jo_dar_gaya": 2.03,
}

## moment: rank; `after`: seconds of silence before the line; `room`: seconds from the event to
## the end of the moment, a longer clip is never chosen; chance; pause in seconds before the
## same fighter speaks at such a moment again; and the clips of each fighter, or of the studio.
const MOMENTS: Dictionary[StringName, Dictionary] = {
	# The bell rings 1.67 s after the round appears: time for one of them, in turn.
	&"intro": {rank = Rank.MAIN, room = 1.64,
		modi = [&"modi/bhaiyon_behnon", &"modi/not_agree"], gandhi = [&"gandhi/daro_mat", &"gandhi/satya_ki_raah"],
		rahul = [&"rahul/namaskar", &"rahul/kisi_cheez_se"],
		kejriwal = [&"kejriwal/karo_na_bhai", &"kejriwal/ziddi"],
		mamata = [&"mamata/street_fighter", &"mamata/khela_hobe_2"]},
	# Shouts that belong to one move.
	&"Mic Drop": {rank = Rank.SHOUT, room = 1.0, chance = 0.85, pause = 6.0, modi = [&"modi/bhaiyon_behnon"]},
	&"Jhappi Grab": {rank = Rank.SHOUT, room = 0.9, chance = 0.9, pause = 6.0, modi = [&"modi/gale_milna"]},
	&"56-inch Chest": {rank = Rank.SHOUT, room = 0.9, chance = 0.9, pause = 6.0, modi = [&"modi/chhappan_inch"]},
	&"Salt Wave": {rank = Rank.SHOUT, room = 1.0, chance = 0.85, pause = 6.0, gandhi = [&"gandhi/daro_mat"]},
	&"Lathi Sweep": {rank = Rank.SHOUT, room = 1.2, chance = 0.8, pause = 6.0, gandhi = [&"gandhi/pahunch_jaunga"]},
	&"Charkha Shield": {rank = Rank.SHOUT, room = 1.2, chance = 0.8, pause = 6.0, gandhi = [&"gandhi/vaar_karne_do", &"gandhi/nahin_beta_sach"]},
	&"Aloo Toss": {rank = Rank.SHOUT, room = 1.0, chance = 0.85, pause = 6.0, rahul = [&"rahul/aloo_daalo"]},
	&"Bharat Jodo Dash": {rank = Rank.SHOUT, room = 1.2, chance = 0.8, pause = 6.0, rahul = [&"rahul/daro_mat"]},
	&"Escape Velocity": {rank = Rank.SHOUT, room = 1.2, chance = 0.9, pause = 6.0,
		rahul = [&"rahul/escape_velocity", &"rahul/nikal_jaayenge"]},
	# Without these words he coughs, see CLOUD.
	&"Khaansi Cloud": {rank = Rank.SHOUT, room = 1.1, chance = 0.35, pause = 10.0, kejriwal = [&"kejriwal/thodi_khaansi"]},
	&"Jhaadu Sweep": {rank = Rank.SHOUT, room = 1.0, chance = 0.8, pause = 6.0, kejriwal = [&"kejriwal/karo_phir"]},
	&"Dharna": {rank = Rank.SHOUT, room = 1.1, chance = 0.9, pause = 6.0, kejriwal = [&"kejriwal/ziddi"]},
	&"Andhbhakt": {rank = Rank.SHOUT, room = 1.75, chance = 0.9, pause = 8.0, modi = [&"modi/tejasvi"]},
	&"Penalty Kick": {rank = Rank.SHOUT, room = 1.0, chance = 0.85, pause = 6.0, mamata = [&"mamata/khela_hobe"]},
	&"Scooty Ride": {rank = Rank.SHOUT, room = 1.75, chance = 0.85, pause = 6.0, mamata = [&"mamata/catch_me"]},
	&"Cholbe Na!": {rank = Rank.SHOUT, room = 0.9, chance = 0.9, pause = 6.0, mamata = [&"mamata/cholbe_na"]},
	&"Godi Media": {rank = Rank.SHOUT, room = 1.4, chance = 0.85, pause = 6.0, modi = [&"modi/kya_scene_hai"]},
	# The picture stands still for 0.75 s and the blow lands after about 1.8 s; the words may end just
	# after it, so that they can wait for the line before instead of cutting it.
	&"super": {rank = Rank.SUPER, room = 2.2, modi = [&"modi/ghar_mein_ghus_ke"], gandhi = [&"gandhi/ek_din_phasoge"],
		rahul = [&"rahul/sona_niklega", &"rahul/aloo_daalo"],
		kejriwal = [&"kejriwal/bijli_muft"],
		mamata = [&"mamata/khela_hobe_2", &"mamata/khela_hobe"]},
	&"hurt": {rank = Rank.SHOUT, room = 1.1, chance = 0.8, pause = 7.0,
		modi = [&"modi/oh_my_god"], gandhi = [&"gandhi/vaar_karne_do"],
		rahul = [&"rahul/sorry", &"rahul/maar_dijiye"],
		kejriwal = [&"kejriwal/galat_kya", &"kejriwal/pareshaan"],
		mamata = [&"mamata/this_is_wrong", &"mamata/chai_na"]},
	&"armor": {rank = Rank.SHOUT, room = 1.3, pause = 8.0,
		modi = [&"modi/nahin_hota_mitron"], gandhi = [&"gandhi/vaar_karne_do"],
		rahul = [&"rahul/maar_dijiye", &"rahul/sardi"],
		kejriwal = [&"kejriwal/power_hai", &"kejriwal/galat_kya"],
		mamata = [&"mamata/dont_care", &"mamata/durbol_noi"]},
	&"counter": {rank = Rank.LINE, room = 1.5, pause = 5.0,
		modi = [&"modi/nahin_hota_mitron"], gandhi = [&"gandhi/nahin_beta_sach", &"gandhi/palat_kar_nahin"],
		rahul = [&"rahul/kya_baat", &"rahul/maza_aaya"],
		kejriwal = [&"kejriwal/kar_na", &"kejriwal/karo_phir"],
		mamata = [&"mamata/kichhutei_na", &"mamata/dadagiri"]},
	&"escape": {rank = Rank.LINE, room = 1.55, chance = 0.6, pause = 10.0,
		modi = [&"modi/not_agree"], gandhi = [&"gandhi/nahin_beta_sach"],
		rahul = [&"rahul/nikal_jaayenge"],
		kejriwal = [&"kejriwal/gaayab"],
		mamata = [&"mamata/kichhutei_na"]},
	# The other one lies on the floor.
	&"taunt": {rank = Rank.LINE, room = 1.55, chance = 0.55, pause = 10.0,
		modi = [&"modi/not_agree", &"modi/kya_scene_hai"], gandhi = [&"gandhi/yaad_karna", &"gandhi/satya_ki_raah"],
		rahul = [&"rahul/maza_aaya", &"rahul/kya_baat"],
		kejriwal = [&"kejriwal/bhaagte_kyon", &"kejriwal/jaana_padega", &"kejriwal/kar_na"],
		mamata = [&"mamata/boshun", &"mamata/jitbe_ghenchu", &"mamata/dont_care"]},
	# Once a round, as soon as the two stand apart or one is down.
	&"low_health": {rank = Rank.LINE, room = 1.75, modi = [&"modi/fakir_aadmi"], gandhi = [&"gandhi/apni_raah"],
		rahul = [&"rahul/darr_lagta"],
		kejriwal = [&"kejriwal/aam_log"],
		mamata = [&"mamata/durbol_noi"]},
	# The finisher takes 4.33 s and its line may end just after it, so it can wait for the studio.
	&"finish_him": {rank = Rank.MAIN, after = 0.1, room = 5.0, studio = [&"common/jo_dar_gaya"]},
	&"finisher": {rank = Rank.MAIN, after = 0.2, room = 5.0,
		modi = [&"modi/legal_tender", &"modi/na_khaunga"], gandhi = [&"gandhi/teen_goliyon", &"gandhi/palat_kar_nahin"],
		rahul = [&"rahul/khatam_tata"],
		kejriwal = [&"kejriwal/mil_jul"],
		mamata = [&"mamata/hamba"]},
	&"time_up": {rank = Rank.MAIN, after = 0.2, room = 1.5, studio = [&"common/aayein"]},
	# 2.83 s from the end of a round to the next one.
	&"round_won": {rank = Rank.MAIN, after = 0.8, room = 2.75,
		modi = [&"modi/maza_nahin_aa_raha", &"modi/rona_band", &"modi/kya_scene_hai", &"modi/takleef"],
		gandhi = [&"gandhi/yaad_karna", &"gandhi/ek_din_phasoge", &"gandhi/jis_raah"],
		rahul = [&"rahul/maza_aa_gaya", &"rahul/disturbance", &"rahul/sardi"],
		kejriwal = [&"kejriwal/shaant", &"kejriwal/daaru_nahin", &"kejriwal/humne_kar_diya"],
		mamata = [&"mamata/thanda_cool", &"mamata/chhi_chhi", &"mamata/jitbe_ghenchu"]},
	&"last_round": {rank = Rank.MAIN, after = 0.6, room = 2.75, studio = [&"common/abhi_maza"]},
	&"match_over": {rank = Rank.MAIN, after = 0.3, room = 6.0, studio = [&"common/khel_khatam"]},
	&"win": {rank = Rank.MAIN, after = 0.3, room = 9.0,
		modi = [&"modi/sab_changa", &"modi/chhappan_seena", &"modi/desh_nahin_jhukne", &"modi/tejasvi_log"],
		gandhi = [&"gandhi/sach_bolo", &"gandhi/chemical_locha", &"gandhi/barson_pehle", &"gandhi/madad_karne"],
		rahul = [&"rahul/dukaan", &"rahul/aloo_sona", &"rahul/jalebi", &"rahul/khatam_kahani"],
		kejriwal = [&"kejriwal/gazab", &"kejriwal/dilli_walon", &"kejriwal/dawa_daaru", &"kejriwal/love_too"],
		mamata = [&"mamata/himmat", &"mamata/takraega", &"mamata/royal_tiger", &"mamata/didi_tiger"]},
	&"lose": {rank = Rank.MAIN, after = 0.8, room = 14.0,
		modi = [&"modi/jhola_leke"], gandhi = [&"gandhi/kamzor_hoon", &"gandhi/chalta_hoon"],
		rahul = [&"rahul/sweater", &"rahul/sorry_sorry"],
		kejriwal = [&"kejriwal/thodi_kami", &"kejriwal/kahan_se_kahan"],
		mamata = [&"mamata/hindi", &"mamata/seekh", &"mamata/shobha"]},
	&"draw": {rank = Rank.MAIN, after = 0.3, room = 5.0, studio = [&"common/aayein"]},
}

## Sounds without words: strength (a stronger one may interrupt a weaker), chance, pause, how many.
const GRUNTS: Dictionary[StringName, Dictionary] = {
	&"effort_light": {strength = 1, chance = 0.25, pause = 1.2, modi = 3, gandhi = 3, rahul = 3, kejriwal = 3, mamata = 3},
	&"effort_heavy": {strength = 2, chance = 0.5, pause = 1.0, modi = 3, gandhi = 3, rahul = 2, kejriwal = 2, mamata = 2},
	&"pain_light": {strength = 2, chance = 0.45, pause = 0.6, modi = 3, gandhi = 3, rahul = 2, kejriwal = 2, mamata = 2},
	&"pain_heavy": {strength = 3, chance = 0.8, pause = 0.5, modi = 2, gandhi = 3, rahul = 2, kejriwal = 3, mamata = 2},
	&"fall": {strength = 5, chance = 1.0, pause = 0.0, modi = 1, gandhi = 2, rahul = 1, kejriwal = 2, mamata = 1},
	&"cough": {strength = 4, chance = 1.0, pause = 0.0, kejriwal = 3},
}

## One mouth for all words, so two can never speak at once. Grunts have two players for each
## fighter: the old one fades while the next one starts.
var _mouth: AudioStreamPlayer = AudioStreamPlayer.new()
var _throats: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer = AudioStreamPlayer.new()
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _streams: Dictionary[StringName, AudioStream] = {}
var _sim: FightSim
var _now: float = 0.0

## The line being said.
var _clip: StringName = &""
var _who: int = -1
var _rank: int = 0
var _until: float = 0.0
## From when on it is faded away for a more important one, or -1.
var _fading: float = -1.0
## Lines that wait for their turn: [clip, who, rank, from, latest start, moment, pitch]
var _queue: Array[Array] = []
var _quiet_until: float = 0.0
## "moment who" -> time from which it may speak again.
var _ready_at: Dictionary[String, float] = {}
## clip -> how often it was used, for fair turns; `_said` counts only this match.
var _used: Dictionary[StringName, int] = {}
var _said: Dictionary[StringName, int] = {}
var _last: StringName = &""

## Which player each fighter used last, and which of the four are fading.
var _throat: Array[int] = [0, 1]
var _hushed: Array[bool] = [false, false, false, false]
var _grunt_until: Array[float] = [0.0, 0.0]
var _grunt_strength: Array[int] = [0, 0]
var _grunt: Array[StringName] = [&"", &""]
## 0: healthy, 1: wants to say so, 2: said in this round.
var _low: Array[int] = [0, 0]
var _low_since: Array[float] = [0.0, 0.0]
var _intro_first: int = 0
var _duck: float = 0.0
var _duck_until: float = 0.0


func _ready() -> void:
	add_to_group(&"voices")
	_random.randomize()
	_mouth.bus = SoundSettings.bus(SoundSettings.VOICE)
	add_child(_mouth)
	for i: int in 4:
		_throats.append(AudioStreamPlayer.new())
		_throats[i].bus = SoundSettings.bus(SoundSettings.VOICE)
		add_child(_throats[i])
	_music.bus = SoundSettings.bus(SoundSettings.MUSIC)
	_music.volume_db = MUSIC_VOLUME
	_music.stream = load(MUSIC)
	(_music.stream as AudioStreamOggVorbis).loop = true
	add_child(_music)
	for clip: StringName in all_clips():
		_streams[clip] = stream_of(clip)
	reset()


func _exit_tree() -> void:
	SoundSettings.lower(SoundSettings.FIGHT, 0.0)
	SoundSettings.lower(SoundSettings.MUSIC, 0.0)


## A new match: silence, and every joke may be told again.
func reset() -> void:
	_mouth.stop()
	for throat: AudioStreamPlayer in _throats:
		throat.stop()
	_grunt_until = [0.0, 0.0]
	_music.stop()
	_until = _now - GAP
	_fading = -1.0
	_queue.clear()
	_ready_at.clear()
	_said.clear()
	_quiet_until = 0.0
	_low = [0, 0]
	_intro_first = _random.randi_range(0, 1)
	_sim = null


## Call once for each event that really happened. It may come some ticks late.
func on_event(sim: FightSim, event: Array) -> void:
	_sim = sim
	var who: int = event[1]
	match event[0]:
		FightSim.Event.ROUND:
			_start_round(event[2])
		FightSim.Event.SWING:
			_swing(who, event[2])
		FightSim.Event.GRAB:
			if event[2] == Move.Id.SPECIAL_FORWARD:
				_ask(_title(who, event[2]), who, _is_power(who, event[2]))
		FightSim.Event.HIT:
			_suffer(event[2], event[4])
		FightSim.Event.THROW:
			_suffer(1 - who, 4)
		FightSim.Event.ARMOR:
			if not _ask(&"armor", who):
				_groan(&"pain_light", who)
		FightSim.Event.COUNTER:
			_suffer(event[2], 3)
			_ask(&"counter", who)
		FightSim.Event.REFLECT:
			_ask(&"counter", who)
		FightSim.Event.ESCAPE:
			_ask(&"escape", who)
		FightSim.Event.SHOT:
			if event[2] == Move.Shot.COUGH:
				_groan(&"cough", who)
		FightSim.Event.SUPER:
			_ask(&"super", who)
		FightSim.Event.LAND:
			if sim.phase == FightSim.Phase.FIGHT and sim.fighters[who].health > 0:
				_ask(&"taunt", 1 - who)
		FightSim.Event.TIME_UP:
			_end_fighting()
			_ask(&"time_up", CROWD)
		FightSim.Event.FINISH_HIM:
			_end_fighting()
			_ask(&"finish_him", CROWD)
		FightSim.Event.FINISHER:
			_ask(&"finisher", who)
		FightSim.Event.KNOCK_OUT:
			_end_fighting()
			_groan(&"fall", who)
		FightSim.Event.ROUND_WON:
			_end_round(who)
		FightSim.Event.MATCH_WON:
			if who == 2:
				_ask(&"draw", CROWD)
			else:
				_ask(&"win", who)
				_ask(&"lose", 1 - who)


## True while a line with words can be heard.
func is_speaking() -> bool:
	return _now < _until


func _start_round(number: int) -> void:
	_queue.clear()
	_low = [0, 0]
	if not _music.playing:
		_music.play()
	_ask(&"intro", (_intro_first + number - 1) % 2)


func _end_round(who: int) -> void:
	_end_fighting()
	var wins: Array[int] = [_sim.fighters[0].wins, _sim.fighters[1].wins]
	if maxi(wins[0], wins[1]) >= FightSim.ROUNDS_TO_WIN:
		_ask(&"match_over", CROWD)
	elif wins[0] == wins[1]:
		_ask(&"last_round", CROWD)
	elif who < 2:
		_ask(&"round_won", who)


## Remarks about the fight are too late now.
func _end_fighting() -> void:
	_low = [2, 2]
	_queue = _queue.filter(func(line: Array) -> bool: return line[2] == Rank.MAIN)


func _swing(who: int, move: int) -> void:
	if Move.is_super(move) or move == Move.Id.GRAB:
		return
	if move in SPECIALS:
		if not _ask(_title(who, move), who, _is_power(who, move)) and _title(who, move) != CLOUD:
			_groan(&"effort_heavy", who)
	elif move in HEAVY:
		_groan(&"effort_heavy", who)
	elif move in [Move.Id.KICK, Move.Id.LOW_KICK, Move.Id.AIR_KICK]:
		_groan(&"effort_heavy", who, 0.5)
	else:
		_groan(&"effort_light", who)


## A full bar opened this move: that is rare, so it always gets its words. The cloud may cough.
func _is_power(who: int, move: int) -> bool:
	return _sim.defs[who].bar_of(move) >= 0 and _title(who, move) != CLOUD


func _title(who: int, move: int) -> StringName:
	return StringName(_sim.known_move(who, move).title)


## Ranks: 1 and 2 are punches, 3 kicks, 4 specials, 5 Supers; attacks in the air have 0.
func _suffer(who: int, rank: int) -> void:
	var health: int = _sim.fighters[who].health
	if health <= 0:
		return # His last cry comes with the K.O.
	if health <= LOW_HEALTH and _low[who] == 0 and not _sim.practice and _sim.phase == FightSim.Phase.FIGHT:
		_low[who] = 1
		_low_since[who] = _now
	if rank >= 4:
		# First the cry of pain, or words instead of it.
		if not _ask(&"hurt", who):
			_groan(&"pain_heavy", who)
	else:
		_groan(&"pain_light", who, 1.6 if rank == 3 else 1.0)


## `who` is the fighter that speaks, or CROWD for the studio. Returns whether the line is said
## or waits for its turn. `sure`: neither chance nor the quiet after a line may stop it, only
## somebody who is speaking.
func _ask(moment: StringName, who: int, sure: bool = false) -> bool:
	var rule: Dictionary = MOMENTS.get(moment, {})
	if rule.is_empty():
		return false
	var rank: int = rule["rank"]
	var key: String = "%s %d" % [moment, who]
	if rank < Rank.SUPER:
		if is_speaking() or not _queue.is_empty():
			return false
		if not sure and (_now < _quiet_until or _now < _ready_at.get(key, 0.0)):
			return false
		if not sure and _random.randf() >= (rule.get("chance", 1.0) as float):
			_ready_at[key] = _now + 1.0
			return false
	# The same fighter on both sides: the second one sounds a little deeper.
	var twin: bool = who == 1 and _sim.defs[0].id == _sim.defs[1].id
	var pitch: float = 0.92 if twin else 1.0
	var after: float = rule.get("after", 0.0)
	var room: float = rule["room"]
	var clip: StringName = _choose(rule.get("studio" if who == CROWD else String(_sim.defs[who].id), []),
		(room - after) * pitch, rank < Rank.SUPER and not sure)
	if clip == &"":
		return false
	_ready_at[key] = _now + (rule.get("pause", 0.0) as float)
	_used[clip] = _used.get(clip, 0) + 1
	_queue.append([clip, who, rank, _now + after, _now + room - _streams[clip].get_length() / pitch, moment, pitch])
	_take_turns()
	return true


## The clip used least so far, and only if it fits. Never the last one, except a big one after a while.
func _choose(clips: Array, room: float, limited: bool) -> StringName:
	var fitting: Array = clips.filter(func(clip: StringName) -> bool:
		return (clip != _last or (not limited and _now > _until + AGAIN)) and _streams[clip].get_length() <= room \
			and not (limited and _said.get(clip, 0) >= MOST) \
			and not _queue.any(func(line: Array) -> bool: return line[0] == clip))
	if fitting.is_empty():
		return &""
	var least: int = fitting.map(func(clip: StringName) -> int: return _used.get(clip, 0)).min()
	fitting = fitting.filter(func(clip: StringName) -> bool: return _used.get(clip, 0) == least)
	return fitting[_random.randi() % fitting.size()]


## Lets the next line begin, if it is time. A line waits for the one before it as long as it
## still fits; if not, the more important one stays.
func _take_turns() -> void:
	while not _queue.is_empty():
		var line: Array = _queue[0]
		if _now > line[4] + 0.001:
			_queue.pop_front() # Its moment is over.
			continue
		if _now < line[3]:
			return
		if is_speaking():
			if _fading < 0.0 and line[2] > _rank and _until + GAP > line[4]:
				_fading = _now
				_until = _now + FADE
				stopped.emit(_clip, _who)
			return
		if _now < _until + GAP and _fading < 0.0:
			return
		_queue.pop_front()
		_speak(line[0], line[1], line[2], line[5], line[6])
		return


func _speak(clip: StringName, who: int, rank: int, moment: StringName, pitch: float) -> void:
	if who < 2:
		_hush(who)
	var seconds: float = _streams[clip].get_length() / pitch
	_mouth.stream = _streams[clip]
	_mouth.pitch_scale = pitch
	_mouth.volume_db = VOICE_VOLUME
	_mouth.play()
	_clip = clip
	_last = clip
	_who = who
	_rank = rank
	_until = _now + seconds
	_fading = -1.0
	_said[clip] = _said.get(clip, 0) + 1
	_quiet_until = _until + (1.0 if rank == Rank.MAIN else QUIET)
	said.emit(TEXTS[clip], who, seconds)
	started.emit(moment, clip, who, seconds)


## A sound without words, if this fighter's mouth is free.
func _groan(kind: StringName, who: int, chance: float = 1.0) -> void:
	var rule: Dictionary = GRUNTS[kind]
	var key: String = "%s %d" % [kind, who]
	if (is_speaking() and _who == who) or _now < _ready_at.get(key, 0.0):
		return
	var strength: int = rule["strength"]
	if _now < _grunt_until[who] and (strength < 3 or strength <= _grunt_strength[who]):
		return
	if _random.randf() >= (rule["chance"] as float) * chance:
		return
	var id: StringName = _sim.defs[who].id
	var number: int = rule[String(id)]
	var clip: StringName = &""
	for i: int in 4:
		clip = StringName("%s/%s_%d" % [id, kind, _random.randi_range(1, number)])
		if clip != _grunt[who]:
			break
	_hush(who)
	_ready_at[key] = _now + (rule["pause"] as float)
	var twin: bool = who == 1 and _sim.defs[0].id == _sim.defs[1].id
	var pitch: float = _random.randf_range(0.97, 1.03) * (0.92 if twin else 1.0)
	_throat[who] = who + (2 if _throat[who] < 2 else 0)
	var throat: AudioStreamPlayer = _throats[_throat[who]]
	_hushed[_throat[who]] = false
	throat.stream = _streams[clip]
	throat.pitch_scale = pitch
	throat.volume_db = VOICE_VOLUME - (7.0 if is_speaking() else 0.0)
	throat.play()
	_grunt[who] = clip
	_grunt_strength[who] = strength
	_grunt_until[who] = _now + _streams[clip].get_length() / pitch
	started.emit(kind, clip, who, _grunt_until[who] - _now)


func _hush(who: int) -> void:
	if _now < _grunt_until[who]:
		_grunt_until[who] = _now
		_hushed[_throat[who]] = true
		stopped.emit(_grunt[who], who)


func _process(delta: float) -> void:
	# The first picture after loading takes long; the fight does not jump ahead then, so neither do we.
	delta = minf(delta, 0.1)
	_now += delta
	if _fading >= 0.0:
		_mouth.volume_db = lerpf(VOICE_VOLUME, -40.0, clampf((_now - _fading) / FADE, 0.0, 1.0))
		if _now >= _until:
			_mouth.stop()
	for i: int in 4:
		if _hushed[i]:
			_throats[i].volume_db -= delta * 600.0
			if _throats[i].volume_db < -40.0:
				_throats[i].stop()
				_hushed[i] = false
	_take_turns()
	_complain()
	if is_speaking():
		_duck_until = _now + DUCK_HOLD
	_duck = move_toward(_duck, 1.0 if _now < _duck_until else 0.0, delta * (10.0 if _now < _duck_until else 2.0))
	SoundSettings.lower(SoundSettings.FIGHT, _duck * DUCK_FIGHT)
	SoundSettings.lower(SoundSettings.MUSIC, _duck * DUCK_MUSIC)


## Low health is worth a whole sentence, but not in the middle of a fist fight.
func _complain() -> void:
	for who: int in 2:
		if _low[who] != 1:
			continue
		if _now > _low_since[who] + 6.0:
			_low[who] = 2
		elif _calm() and _ask(&"low_health", who):
			_low[who] = 2


func _calm() -> bool:
	if _sim == null or _sim.phase != FightSim.Phase.FIGHT:
		return false
	var busy: Array[int] = [FighterState.Act.MOVE, FighterState.Act.HIT, FighterState.Act.HOLDING, FighterState.Act.HELD]
	return absi(_sim.fighters[0].x - _sim.fighters[1].x) > 1800 \
		and _sim.fighters[0].act not in busy and _sim.fighters[1].act not in busy


## The recording, or silence of the same length.
static func stream_of(clip: StringName) -> AudioStream:
	if clip not in TEXTS:
		return load(GRUNT_FOLDER + clip + ".ogg")
	var path: String = FOLDER + clip + ".ogg"
	if ResourceLoader.exists(path):
		return load(path)
	var silence: AudioStreamWAV = AudioStreamWAV.new()
	silence.mix_rate = 8000
	var samples: PackedByteArray = []
	samples.resize(int(SECONDS[clip] * silence.mix_rate))
	silence.data = samples
	return silence


static func all_clips() -> Array[StringName]:
	var found: Array[StringName] = []
	found.assign(TEXTS.keys())
	for kind: StringName in GRUNTS:
		for id: StringName in Fighters.ALL:
			for i: int in GRUNTS[kind].get(String(id), 0) as int:
				found.append(StringName("%s/%s_%d" % [id, kind, i + 1]))
	return found
