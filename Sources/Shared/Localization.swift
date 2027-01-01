import Foundation

/// Vertaalt een schermtekst naar de gekozen taal (Engels of Nederlands).
func tr(_ text: String) -> String {
    let dutch = (UserDefaults.standard.string(forKey: "appLanguage") ?? "nl") == "nl"
    guard let pair = mhTranslations[text] else { return text }
    return dutch ? pair.nl : pair.en
}

private let mhTranslations: [String: (en: String, nl: String)] = {
    let table = """
    Home|Home
    Open in VLC|Open in VLC
    VLC is not installed on this device.|VLC is niet geïnstalleerd op dit apparaat.
    You stopped at|Je was gestopt op
    Lossless audio|Lossless geluid
    Resume|Hervatten
    Watched films and episodes are sent to Trakt.|Bekeken films en afleveringen worden naar Trakt gestuurd.
    Watched films and episodes are sent to Simkl.|Bekeken films en afleveringen worden naar Simkl gestuurd.
    Go to this address on your phone and enter the code|Ga op je telefoon naar dit adres en vul de code in
    Sign-in failed. Try again.|Aanmelden mislukt. Probeer opnieuw.
    Disconnect|Ontkoppelen
    Enter PIN|Voer pincode in
    Set PIN|Pincode instellen
    Change PIN|Pincode wijzigen
    Remove PIN|Pincode verwijderen
    Spoiler shield|Spoilerschild
    Next episode|Volgende aflevering
    Couldn't load films and series.|Films en series laden mislukt.
    Couldn't load the cast.|Cast laden mislukt.
    Check your internet connection.|Controleer je internetverbinding.
    Try again|Opnieuw proberen
    en|nl
    Picture, audio and subtitles|Beeld, audio en ondertitels
    SPEED|SNELHEID
    No subtitles found in your language.|Geen ondertitels in jouw taal gevonden.
    Timing|Timing
    Show subtitles earlier|Ondertitels eerder tonen
    Show subtitles later|Ondertitels later tonen
    All|Alles
    KNOWN FOR|BEKEND VAN
    Directed by|Regie
    Your media servers|Jouw mediaservers
    Verbonden|Verbonden
    Trakt koppelen|Trakt koppelen
    Trakt beheren|Trakt beheren
    Simkl koppelen|Simkl koppelen
    Simkl beheren|Simkl beheren
    Full access|Volledige toegang
    Best available|Beste kwaliteit
    Offline|Offline
    actief|actief
    Picture|Afbeelding
    Annuleer|Annuleer
    Standaard profiel|Standaard profiel
    Als standaard|Als standaard
    Created by|Bedacht door
    Ratings and awards|Scores en prijzen
    Choose an episode to see streams|Kies een aflevering om streams te zien
    When on, subtitles for what you play are fetched from OpenSubtitles and shown over the video.|Als dit aan staat, worden ondertitels opgehaald bij OpenSubtitles en over het beeld getoond.
    This is how your subtitles will look.|Zo zien je ondertitels eruit.
    How the subtitles MediaHub shows look on this profile. These settings apply to all text subtitles in the MediaHub player.|Zo zien de ondertitels van MediaHub eruit op dit profiel. Dit geldt voor alle tekstondertitels in de MediaHub-speler.
    English|Engels
    Spanish|Spaans
    French|Frans
    German|Duits
    Italian|Italiaans
    Portuguese|Portugees
    Portuguese (Brazil)|Portugees (Brazilië)
    Dutch|Nederlands
    Polish|Pools
    Swedish|Zweeds
    Turkish|Turks
    Russian|Russisch
    Arabic|Arabisch
    Japanese|Japans
    Korean|Koreaans
    Chinese (Simplified)|Chinees (vereenvoudigd)
    Small|Klein
    Medium small|Iets kleiner
    Normal|Normaal
    Large|Groot
    Larger|Groter
    Huge|Enorm
    White|Wit
    Yellow|Geel
    Cyan|Cyaan
    Green|Groen
    None|Geen
    Thin|Dun
    Medium|Gemiddeld
    Thick|Dik
    Heavy|Zwaar
    Solid|Vol
    Bottom|Onderaan
    Higher|Hoger
    Highest|Hoogst
    Sign in with your opensubtitles.com account.|Log in met je account van opensubtitles.com.
    Sign in with a code. Nothing to type on the Apple TV.|Log in met een code. Niets typen op de Apple TV.
    Go to plex.tv/link and enter this code:|Ga naar plex.tv/link en vul deze code in:
    Sign in with Plex|Inloggen met Plex
    Could not reach Plex.|Plex niet bereikbaar.
    Connected|Verbonden
    No reachable Plex server found.|Geen bereikbare Plex-server gevonden.
    Address|Adres
    With its port, as you open it in a browser.|Met poort, zoals je het in een browser opent.
    Your Jellyfin or Emby username.|Je gebruikersnaam van Jellyfin of Emby.
    Only used to sign in. MediaHub keeps the server's sign-in key, not your password.|Alleen om in te loggen. MediaHub bewaart de sleutel van de server, niet je wachtwoord.
    Password (leave empty if none)|Wachtwoord (leeg als je er geen hebt)
    Add server|Server toevoegen
    Sign in failed. Check the address and your details.|Inloggen mislukt. Controleer het adres en je gegevens.
    On|Aan
    AetherEngine plays inside MediaHub. External players such as Infuse, VLC and Outplayer open the stream in their own app.|AetherEngine speelt direct binnen MediaHub. Externe spelers zoals Infuse, VLC en Outplayer openen de stream in hun eigen app.
    Choose a theme|Kies een thema
    Home rows and order|Startscherm rijen & volgorde
    Reset to default|Reset naar standaard
    No downloads yet|Nog geen downloads
    Films and episodes you save offline appear here.|Films en afleveringen die je offline opslaat verschijnen hier.
    Protect profiles with a PIN|Bescherm profielen met pincode
    Set a 4-digit PIN|Stel een 4-cijferige pincode in
    Save PIN|Pincode opslaan
    Use this code on your iPad or Apple TV to transfer profiles, settings and My List.|Gebruik deze code op je iPad of Apple TV om profielen, instellingen en My List over te zetten.
    This profile is protected with a PIN.|Dit profiel is beveiligd met een pincode.
    Trackers per profile|Trackers per profiel
    Not connected|Niet verbonden
    Sync your watch history and My List automatically with Trakt.|Synchroniseer je kijkgeschiedenis en My List automatisch met Trakt.
    Track films, series and anime with Simkl.|Houd films, series en anime bij via Simkl.
    This is your default profile|Dit is je standaard profiel
    Set as default profile|Instellen als standaard profiel
    Edit profile|Profiel bewerken
    Trailer cannot open|Trailer kan niet openen
    Install the YouTube app on your Apple TV.|Installeer de YouTube-app op je Apple TV.
    Fetching streams from your add-ons...|Streams ophalen uit je addons...
    No streams found. Check in Settings → Streaming sources that you entered a debrid API key or added your own Stremio add-on.|Geen streams gevonden. Controleer of je in Settings → Streaming sources een Debrid API-key hebt ingevuld of een eigen Stremio-addon hebt toegevoegd.
    External player not opened|Externe speler niet geopend
    Search films or series...|Films of series zoeken...
    Your list is still empty|Je lijst is nog leeg
    Tap + My List on a film or series to save it here.|Tik op + My List bij een film of serie om hem hier op te slaan.
    https://... or stremio://...|https://... of stremio://...
    Audio and subtitles|Audio en ondertitels
    OPENSUBTITLES ACCOUNT|OPENSUBTITLES-ACCOUNT
    Sign in with your opensubtitles.com account. You also need your own API key.|Log in met je account van opensubtitles.com. Je hebt ook een eigen API-sleutel nodig.
    Sign in|Inloggen
    Sign out|Uitloggen
    Username|Gebruikersnaam
    Password|Wachtwoord
    Sign in failed. Check your details and API key.|Inloggen mislukt. Controleer je gegevens en API-sleutel.
    SUBTITLES|ONDERTITELS
    SUBTITLE STYLE|STIJL ONDERTITELS
    LANGUAGE|TAAL
    Size|Grootte
    Colour|Kleur
    Outline|Rand
    Background|Achtergrond
    Position|Positie
    Key added|Sleutel toegevoegd
    Not set up|Niet ingesteld
    NOW SHOWING|NU TE ZIEN
    Off|Uit
    Search|Zoeken
    Discover|Ontdekken
    My List|Mijn lijst
    In My List|In mijn lijst
    Settings|Instellingen
    SETTINGS|INSTELLINGEN
    Play|Afspelen
    Details|Details
    Trailer|Trailer
    Mark as watched|Markeer als bekeken
    Watched|Bekeken
    CONTINUE WATCHING|VERDER KIJKEN
    Pick up where you left off|Ga verder waar je was
    COMING SOON|BINNENKORT
    New films|Nieuwe films
    BECAUSE YOU WATCHED|OMDAT JE KEEK NAAR
    TRENDING MOVIES|TRENDING FILMS
    POPULAR MOVIES|POPULAIRE FILMS
    Popular right now|Nu populair
    MORE LIKE THIS|MEER ZOALS DIT
    CAST|CAST
    Who's watching?|Wie kijkt er?
    Edit profiles|Profielen bewerken
    Done|Klaar
    Add profile|Profiel toevoegen
    New profile|Nieuw profiel
    Name|Naam
    Cancel|Annuleer
    Save|Opslaan
    Kids profile|Kids profiel
    Choose an avatar|Kies een icoontje
    Delete profile|Profiel verwijderen
    Switch profile|Van profiel wisselen
    Preferences|Voorkeuren
    Design|Thema
    Home rows|Startschermrijen
    Subtitles|Ondertitels
    Downloads|Downloads
    Profile protection|Profielbeveiliging
    Video player|Videospeler
    Streaming sources|Streamingbronnen
    Connected accounts|Gekoppelde accounts
    Link devices|Apparaten koppelen
    WATCHING|KIJKEN
    SOURCES AND ACCOUNTS|BRONNEN EN ACCOUNTS
    What to show|Wat tonen
    Hide anime|Anime verbergen
    Hide Indian cinema|Indiase films verbergen
    Hide talk, news and reality TV|Talkshows, nieuws en reality verbergen
    Hidden titles stay out of Home and Search. My List is not affected.|Verborgen titels blijven weg uit Home en Search. My List blijft onaangetast.
    Minimum rating|Minimale score
    Hide languages|Talen verbergen
    Playback|Afspelen
    Rotate the Home banner|Home-banner laten wisselen
    Trailer button|Trailerknop
    Shows a trailer button on the Home banner (opens YouTube).|Toont een trailerknop op de Home-banner (opent YouTube).
    Welcome screen|Welkomstscherm
    A short greeting with your name when you pick a profile.|Een korte begroeting met je naam wanneer je een profiel kiest.
    Always use the VLC player|Altijd de VLC-speler gebruiken
    For streams where the Apple player shows a black screen.|Voor streams waarbij de Apple-speler zwart beeld geeft.
    Language|Taal
    Automatic default profile|Automatisch standaard profiel
    Skip this screen when opening the app.|Sla dit scherm over bij het openen van de app.
    Verify|Verifiëren
    Verifying...|Bezig met verifiëren...
    """
    var result: [String: (en: String, nl: String)] = [:]
    for line in table.split(separator: "\n") {
        let p = line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        guard p.count == 2 else { continue }
        result[p[0]] = (p[0], p[1])
        result[p[1]] = (p[0], p[1])
    }
    return result
}()
