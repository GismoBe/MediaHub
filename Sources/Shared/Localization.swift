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
