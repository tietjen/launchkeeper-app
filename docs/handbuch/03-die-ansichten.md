# Die Ansichten

Die Liste aller Einträge beantwortet die Frage „Was startet hier?“. Für andere Fragen hat
LaunchKeeper eigene **Ansichten** — in der Seitenleiste unter **Ansichten** und, ganz unten, die
**Warteschlange** und den **Verlauf**. Ganz oben in der Seitenleiste steht seit 1.6 die
**Übersicht**: die Startseite, die sagt, wo es etwas zu tun gibt. Jede beginnt mit einem grauen
Satz, der sagt, was sie zeigt und was du dort tun kannst.

| Ansicht | Die Frage dahinter |
|---|---|
| **Übersicht** (seit 1.6) | Was verdient gerade meine Aufmerksamkeit — und in welchem Zustand ist LaunchKeeper selbst? |
| **Hintergrund** | Welche App darf was im Hintergrund — und warum ist etwas aus? |
| **Pakete** | Was hat ein Installationsprogramm hinterlassen? |
| **Apps** (seit 1.7) | Was gehört zu einer installierten App — und was startet in ihrem Namen? |
| **App-Reste** | Was blieb von gelöschten Apps übrig? |
| **Quarantäne** | Was hat LaunchKeeper weggenommen, und wie kommt es zurück? |
| **Beobachtung** | Was ist neu dazugekommen oder hat sich geändert? |
| **Warteschlange** | Was soll in einem Rutsch erledigt werden? |
| **Verlauf** (seit 1.4) | Was hat LaunchKeeper wirklich ausgeführt — und wie ging es aus? |

## Übersicht

Seit 1.6. Die **Übersicht** ist der erste Eintrag der Seitenleiste, und das Fenster öffnet sich
mit ihr. Sie hat zwei Abschnitte, **Zu tun** und **Zustand**. Jede Kachel nennt eine Zahl oder
ein Wort und darunter in einem Satz, was das bedeutet. **Ein Klick auf eine Kachel öffnet die
Liste hinter der Zahl.** Die Übersicht selbst ändert nichts.

### Zu tun

Hier steht eine Kachel nur, wenn etwas dahintersteckt — in dieser Reihenfolge:

| Kachel | Was sie sagt | Ein Klick öffnet |
|---|---|---|
| **Updates** | wie viele Apps eine neuere Version haben — nur nach einer Prüfung, die du in „Apps“ gestartet hast | [Apps](#updates-anderer-apps) |
| **Inventar unvollständig** | welche Quelle beim Einlesen nicht geantwortet hat; ⇧⌘R versucht es erneut ([Kapitel 2](02-das-inventar.md#wenn-das-inventar-unvollständig-ist)) | nichts — die Kachel informiert nur |
| **Neu seit letztem Blick** | wie viele Einträge dazugekommen sind, seit du das Inventar zuletzt als gesehen markiert hast ([Kapitel 2](02-das-inventar.md#neu-seit-letztem-blick)) | die Liste **Neu seit letztem Blick** im Inventar |
| **Verwaist** | wie viele Einträge auf ein Programm zeigen, das es nicht mehr gibt | **Verwaist** im Inventar |
| **Aufträge mit Problem** | was in der Warteschlange fehlgeschlagen ist oder abgelehnt wurde ([Kapitel 6](06-die-warteschlange.md#fehlgeschlagen-oder-abgelehnt)) | die **Warteschlange** |
| **Aufträge offen** | was in der Warteschlange steht und noch nicht ausgeführt ist — auch, was du von Hand erledigen sollst und noch nicht abgehakt ist | die **Warteschlange** |
| **Quarantäne: fällig** | wie viele Einträge älter sind als die Frist, die Frist in Tagen und — sobald gemessen — was sie belegen; ein Vorschlag zum Löschen, mehr nicht ([unten](#fällige-einträge)) | die **Quarantäne** |
| **App-Reste** | wie viele gelöschte Apps Dateien zurückgelassen haben — erst, nachdem die App-Reste geprüft sind (siehe [Zustand](#zustand)) | **App-Reste** |
| **Hilfsprogramm** | das Hilfsprogramm wartet auf deine Freigabe in den Systemeinstellungen, oder es läuft nach einem Update noch eine alte Version ([Kapitel 4](04-das-hilfsprogramm.md)) | die **Einstellungen** |

Orange Kacheln sind etwas zum Ansehen, rote ein Problem (**Inventar unvollständig**, **Aufträge
mit Problem**, **Hilfsprogramm**). Ein Hilfsprogramm, das du nie eingerichtet hast, ist kein
„Zu tun“ — das ist deine Entscheidung und steht nur unter **Zustand**.

Gibt es nichts, steht dort **Nichts zu tun**: „Keine neuen Einträge, nichts Verwaistes, keine
offenen Aufträge, nichts Fälliges in der Quarantäne.“ Solange das erste Einlesen läuft, steht
dort „Das Inventar wird eingelesen …“.

### Zustand

Diese Kacheln stehen immer da — die Kachel **App-Reste** nur, solange die App-Reste noch nicht
geprüft sind:

| Kachel | Was sie sagt | Ein Klick öffnet |
|---|---|---|
| **Inventar** | die Zahl der Einträge und wann zuletzt eingelesen wurde; „…“, solange das erste Einlesen läuft | **Alle Einträge** |
| **Quarantäne** | die Zahl der Einträge und was sie belegen, oder „Die Quarantäne ist leer.“ | die **Quarantäne** |
| **Beobachtung** | **an** oder **aus**; läuft sie, ob und wie viele Änderungen sie bemerkt hat, die nicht von LaunchKeeper stammen ([Kapitel 7](07-beobachtung.md)) | die **Beobachtung** |
| **App-Reste** | **?** — „Noch nicht geprüft. Ein Klick öffnet die Ansicht und prüft, welche gelöschten Apps Dateien zurückgelassen haben — das dauert etwa eine halbe Minute.“ | **App-Reste**, und die Prüfung beginnt |
| **Hilfsprogramm** | **aus** (nicht eingerichtet), **!** (wartet auf deine Freigabe oder muss neu gestartet werden) oder **bereit** mit der Version | die **Einstellungen** |
| **App-Protokoll** (seit 1.8) | **aus**, **läuft** mit dem Zeitpunkt des letzten Abgleichs, **!** (wartet auf deine Freigabe oder läuft noch in einer älteren Version) oder **?** (eingeschaltet, meldet sich aber nicht) — siehe [Das Protokoll im Hintergrund](#das-protokoll-im-hintergrund) | die **Einstellungen**; läuft der Dienst, die Ansicht **Apps** |
| **Festplattenvollzugriff** | **erteilt**, **nicht erteilt** oder **?**, wenn es sich gerade nicht feststellen lässt ([Kapitel 9](09-sicherheit-und-datenschutz.md#festplattenvollzugriff)) | die **Einstellungen** |

Die Zahl der Einträge richtet sich wie in der Seitenleiste nach **Apple ausblenden**.

Die [App-Reste](#app-reste) prüft LaunchKeeper nicht von selbst: Die Prüfung dauert etwa eine
halbe Minute und sieht in die Ordner anderer Apps, deshalb beginnt sie erst, wenn du die Ansicht
öffnest. Danach verschwindet die Kachel aus **Zustand**; unter **Zu tun** erscheint **App-Reste**
nur, wenn gelöschte Apps Dateien zurückgelassen haben.

### Die rechte Spalte

Neben der Übersicht steht rechts **Neu seit letztem Blick**: die neuen Einträge mit Namen und
Kategorie — höchstens zwölf, darunter **Alle N anzeigen**. Ein Klick auf einen Namen zeigt den
Eintrag im Inventar. Darunter stehen **Als gesehen markieren** und **Zuletzt als gesehen
markiert** mit dem Zeitpunkt; ist nichts neu, steht dort „Nichts Neues.“

**Als gesehen markieren** steht auch in der Symbolleiste der Übersicht, solange etwas neu ist.
Es ändert nichts an den Einträgen — „Neu seit letztem Blick“ beginnt nur wieder bei null
([Kapitel 2](02-das-inventar.md#neu-seit-letztem-blick)).

## Hintergrund

Diese Ansicht baut nach, was macOS unter **Systemeinstellungen › Allgemein › Anmeldeobjekte &
Erweiterungen** zeigt — dieselbe Liste, mit dem, was dahintersteckt.

- **Beim Anmelden öffnen** — Apps, die du (oder sie selbst) als Anmeldeobjekt eingetragen hast.
- **Im Hintergrund erlauben — Apps und Entwickler** — eine Zeile je App oder Entwickler, wie in
  den Systemeinstellungen, mit dem Zustand des Schalters rechts:

  | Anzeige | Bedeutung |
  |---|---|
  | **an** (grün) | darf im Hintergrund laufen |
  | **aus** (grau) | in den Systemeinstellungen ausgeschaltet |
  | **gemischt** (orange) | ein Teil der Komponenten an, ein Teil aus |
  | **App** (blau) | die App selbst ist als Hintergrundobjekt registriert |
  | **–** (grau) | nichts registriert — weder Komponenten noch die App selbst |

- **Im Hintergrund erlauben — ohne Entwicklerangabe** — Einträge, für die macOS keinen
  Entwickler kennt, meist nicht signierte Werkzeuge oder Skripte. Die Systemeinstellungen nennen
  sie nach dem Programm, das sie startet; deshalb tauchen dort Namen wie „bash“ oder „arch“
  mehrfach auf. LaunchKeeper schreibt in die zweite Zeile, was tatsächlich dahintersteckt.

### Schalter oder launchd

Ein Eintrag kann auf zwei Wegen abgeschaltet sein, und die Systemeinstellungen zeigen nur einen
davon:

- **Der Schalter von macOS** — das, was du in den Systemeinstellungen umlegst. Ihn zeigt diese
  Ansicht als „an“ oder „aus“.
- **Eine launchd-Einstellung** — so schaltet LaunchKeeper (oder `launchctl disable`) einen
  Dienst ab. Die Systemeinstellungen sehen das nicht: Dort kann „an“ stehen, während der Dienst
  trotzdem nicht startet. LaunchKeeper markiert solche Zeilen mit einem **orangen Ausrufezeichen**
  („Mindestens eine Komponente ist per launchd deaktiviert — in der Systemeinstellung unsichtbar“).

### Die Detailspalte

Zu einer Zeile zeigt die rechte Spalte die Ampel, die Fakten (App- oder Entwickler-Eintrag, Team,
Anzahl der Komponenten) und darunter **Komponenten** — jede mit ihrem Zustand, „launchd: aus“ und
„läuft“, wo es zutrifft.

Unter den nächsten Schritten:

- **In den Systemeinstellungen umschalten** — **Öffnen** führt dich an die richtige Stelle.
  Diesen Schalter verwaltet macOS selbst; LaunchKeeper schreibt dort nicht hinein.
- **„…“ im Inventar zeigen** — springt zu der einzelnen Komponente in der Liste aller Einträge.
  Dort lässt sie sich einzeln steuern, etwa per launchd deaktivieren.

## Pakete

Installationspakete (`.pkg`) hinterlassen einen **Beleg**: eine Liste aller Dateien, die sie
installiert haben. Diese Ansicht zeigt jeden Beleg auf dem Mac mit **Paket** (der genauen
Paket-ID), **Version**, **Installiert** (Datum), **Dateien**, **Fehlen** und den **Einträgen** im
Inventar, die zu dem Paket gehören.

Fehlen Dateien, wurde das Programm meist schon gelöscht — etwa in den Papierkorb gezogen —, und
der Beleg ist liegen geblieben. Der Knopf **Nur mit fehlenden Dateien** in der Symbolleiste zeigt
nur solche Pakete.

Die Detailspalte urteilt nach den **eigenen** Dateien des Pakets. Geteilte Ordner wie
`/Applications`, die ein Beleg mitführt, zählen dabei nicht — sie gibt es immer.

| Befund | Bedeutung |
|---|---|
| „Installiertes Paket“ | alle eigenen Dateien sind da |
| „Teilweise noch installiert“ | ein Teil fehlt („… von … eigenen Dateien fehlen“) |
| „Installationsbeleg ohne Dateien …“ | das Programm ist weg, nur der Beleg blieb |

Darunter steht, was zu dem Paket **automatisch startet**, und einer von zwei Schritten:

- **Deinstallieren (Vorschau)** — solange noch Dateien da sind. Genommen wird nur, was noch
  **unverändert** vom Paket stammt; veränderte und mit anderen Paketen geteilte Dateien bleiben.
  Was genommen wird, wandert in die Quarantäne und lässt sich wiederherstellen. Erst wenn nichts
  Eigenes mehr übrig ist, wird auch der Beleg vergessen.
- **Beleg entfernen** — wenn alle Dateien längst fehlen. LaunchKeeper vergisst den Beleg und legt
  eine Kopie in die Quarantäne.

Beides braucht Administratorrechte und läuft über das Hilfsprogramm
([Kapitel 4](04-das-hilfsprogramm.md)). Der Plan zeigt vorher Datei für Datei, was sich bewegt und
was bleibt ([Kapitel 5](05-eintraege-aendern.md)).

> Ein App-Paket, das sich seit der Installation selbst aktualisiert hat, bleibt **ganz** stehen.
> Die unveränderte Hälfte herauszunehmen hinterließe eine kaputte App.

## Apps

Seit 1.7. Diese Ansicht dreht die Frage um: nicht „Was startet hier?“, sondern „Was gehört zu
dieser App?“. Sie zeigt jede App aus den Programmordnern (`/Applications` und `~/Applications`)
— und sie **erklärt nur, sie ändert nichts**.

Beim ersten Öffnen liest LaunchKeeper die Apps und ihre Signaturen („Lese die installierten Apps
und ihre Signaturen …“); das dauert etwa eine Sekunde. Jede Zeile nennt Namen und Bundle-ID,
rechts steht, wie viele Einträge des Inventars im Namen der App starten. Heißen zwei Apps gleich,
steht der Pfad dabei. Das Suchfeld sucht in Name, Bundle-ID, Team und Pfad; **Nur Apps, die
etwas starten** blendet alle anderen aus. **Apps neu lesen** liest die Programmordner erneut —
das Inventar liest weiterhin **Neu einlesen** (⌘R).

Unter **Nicht in den Programmordnern** stehen Einträge, deren App woanders liegt (ein
Hilfsprogramm in der Library, eine App aus Homebrew, ein Entwickler-Build) oder nicht mehr
existiert (**fehlt**), und ganz unten **Ohne App**: Shell-Profile, Pfad-Einträge und Dienste, die
zu keinem Bundle gehören. Welche Einträge du hier siehst, richtet sich nach **Apple ausblenden**.

### Die Detailspalte

Oben stehen Bundle-ID, Version, Team und Ort. Darunter folgen zwei Listen.

**Startet automatisch** nennt die Einträge des Inventars, die im Namen der App starten — mit der
Kategorie, dem Grund und einem Wort dafür, wie sicher die Zuordnung ist. **Im Inventar zeigen**
öffnet den Eintrag unter **Alle Einträge**; dort stehen Erklärung und Aktionen.

| Grund | Bedeutung | Wie sicher |
|---|---|---|
| liegt im Bundle | das Programm oder die Datei des Eintrags liegt in der App | sicher |
| von der App angemeldet | der Eintrag der Hintergrundaufgaben nennt das Bundle | sicher |
| die App ist der Wirt | die App trägt die Systemerweiterung oder ist der berechtigte Aufrufer des Hilfsprogramms | sicher |
| trägt die Bundle-ID | der Eintrag heißt genau wie die App | sicher |
| unter dem Namen der App angemeldet | macOS nennt nur den Namen, nicht den Ort | wahrscheinlich |
| Kennung beginnt mit der Bundle-ID | z. B. `com.firma.app.helper` zu `com.firma.app` | wahrscheinlich |
| einzige App dieses Teams | der Eintrag ist vom selben Team signiert, und das Team hat genau eine App installiert | wahrscheinlich |

**Gehört zur App** ist das Protokoll der App: was auf der Platte zu ihr gehört, in drei Stufen.

| Stufe | Was dort steht |
|---|---|
| **Sicher** | Trägt genau die Bundle-ID der App (`Preferences/<Bundle-ID>.plist`, `Caches/<Bundle-ID>` …) ist ein Container, dessen Metadaten sie nennen, oder ein Dienst, der Code aus dem Bundle ausführt oder die App als zugehörig nennt. |
| **Wahrscheinlich** | Passt über einen Namensanfang, ein Label oder eine App-Gruppe — meist richtig, aber nicht beweisbar. |
| **Unklar** | Nur der Name stimmt überein. Zum Ansehen aufgeführt, nie als Vorschlag. |

Jede Zeile nennt den Pfad, die Art (Einstellungen, Zwischenspeicher, Container …) und die Regel,
nach der sie der App zugeordnet ist. Drei Hinweise können dazukommen:

- **Enthält vermutlich deine Daten** — etwa ein Container mit einem Dokumente-Ordner. So etwas
  wird nie zum Entfernen vorgeschlagen.
- **Mit Vorbehalt** — die Zuordnung ist nicht eindeutig, etwa weil zwei Apps dieselbe Bundle-ID
  tragen, die Bundle-ID nur aus zwei Teilen besteht oder der Eintrag eine Verknüpfung ist. Mit
  Vorbehalt ist eine Zeile höchstens „wahrscheinlich“. Im Expertenmodus steht der Grund dabei.
- **Liegt in einem Systemordner** — Ändern bräuchte Administratorrechte.

Ein Rechtsklick auf eine Zeile bietet **Im Finder zeigen** und **Pfad kopieren**.

> **Deine Ordner stehen nie in dieser Liste.** Dokumente, Schreibtisch, Downloads, Bilder, Musik,
> Filme, Öffentlich, iCloud Drive, andere Cloud-Speicher, externe Laufwerke und „Für alle
> Benutzer“ sind ausgenommen — auch wenn die App dort etwas abgelegt hat. Der Grundsatz dieser
> Ansicht: lieber zu wenig vorschlagen als zu viel.

Ohne [Festplattenvollzugriff](09-sicherheit-und-datenschutz.md#festplattenvollzugriff) schaut
LaunchKeeper nicht in die Container anderer Apps — macOS würde sonst nachfragen. Jeder Container
gilt dann als „enthält deine Daten“.

Entfernen lässt sich aus dieser Ansicht noch nichts. Wer eine App loswerden will, löscht sie wie
gewohnt; was sie zurücklässt, findet danach die Ansicht [App-Reste](#app-reste).

### Updates anderer Apps

Seit 1.10 sagt die Ansicht auch, für welche Apps es eine neuere Version gibt. **Nach Updates
suchen** in der Symbolleiste fragt die Update-Quelle jeder App:

| Quelle | Woran LaunchKeeper sie erkennt | Gefragt wird |
|---|---|---|
| **Feed des Herstellers (Sparkle)** | die App nennt in ihrem Bundle einen Update-Feed | der Server des Herstellers, je App eine Anfrage |
| **Mac App Store** | im Bundle liegt ein Beleg des App Store | Apple, mit den Kennungen aller Store-Apps in einer Anfrage |
| **Homebrew** | ein Cask hat die App installiert | `formulae.brew.sh`, je Cask eine Anfrage |

Apps ohne erkennbare Quelle werden nirgends angefragt; bei ihnen steht „Keine bekannte
Update-Quelle“.

**Die Prüfung läuft nur, wenn du sie startest** — nie von selbst, nicht beim Start, nicht nach
Zeit. Der Grund: Jede gefragte Adresse erfährt, dass die App auf einem Mac mit deiner IP-Adresse
installiert ist. Vor der ersten Prüfung zeigt LaunchKeeper deshalb, wie viele Apps und welche
Adressen gefragt würden — jede einzelne, in einer Liste. Schon vorher, ohne jede Anfrage, steht in der Detailspalte jeder App,
woher ihre Updates kämen und wer gefragt würde.

Nach der Prüfung:

- Über der Liste steht das Ergebnis: wie viele Apps ein Update haben, wie viele aktuell sind, wie
  viele Quellen nicht geantwortet haben.
- Die Zeile einer App mit neuerer Version trägt **Update**. **Nur Apps mit Update** in der
  Symbolleiste blendet alles andere aus; gibt es keine mehr, schaltet er sich selbst ab.
- Die Detailspalte zeigt im Abschnitt **Update** die installierte und die angebotene Version, die
  Quelle, wie du das Update einspielst (in der App selbst, im App Store, oder mit dem
  Homebrew-Befehl zum Kopieren) und — wenn die Quelle sie nennt — Datum und Link zu den
  Neuerungen.
- **Vorprüfung:** LaunchKeeper sagt dazu, ob sich das Update **prüfen ließe, bevor es die App
  ersetzt**. „Bestanden“ heißt: Feed und Download kommen über HTTPS, die installierte App enthält
  einen Update-Schlüssel, und der Feed nennt eine Signatur (bei Homebrew: der Cask eine
  Prüfsumme). „Nicht prüfbar“ nennt, was fehlt. Die Vorprüfung liest nur, was die Quellen angeben —
  heruntergeladen und wirklich geprüft wird noch nichts.

Die Ergebnisse gelten bis zum Beenden der App; nach einem Update liest **Apps neu lesen** die neue
Version, und die alte Meldung verschwindet.

#### Aktualisieren

Seit 1.11. Wo sich ein Update prüfen lässt, steht im Abschnitt **Update** der Knopf
**Aktualisieren…**: bei Apps mit Sparkle-Feed, wenn die Vorprüfung bestanden ist, und bei Apps aus
Homebrew, wenn der Cask bekannt ist. App-Store-Apps aktualisiert der App Store. Der Knopf öffnet
einen Dialog, der erst sagt, was geschieht; nichts läuft vor deinem Klick dort.

- **Nur prüfen** (Sparkle) lädt das Update, führt alle Prüfungen durch und verwirft es wieder. Die
  App wird nicht angefasst.
- **Aktualisieren** lädt, prüft und ersetzt die App — nur wenn jede Prüfung besteht: Der Download
  trägt die Signatur des Schlüssels in der **installierten** App, es ist dieselbe App vom selben
  Hersteller in einer neueren Version, ihre Signatur ist gültig, und macOS erkennt sie als
  notarisiert an. Der Dialog zeigt jede Prüfung einzeln, in den Worten des Werkzeugs (englisch,
  wie `launchkeeper update` sie ausgibt).
- Die alte Version kommt in die **Quarantäne** (Art „App aktualisiert (alte Version)“). Dort tauscht
  **Alte Version zurückholen…** beide Versionen wieder — erst mit Plan, dann der Tausch. Daten,
  die die neue Version schon umgewandelt hat, kommen dabei nicht zurück.
- Bei Homebrew lässt LaunchKeeper `brew upgrade --cask` laufen: ohne Passwortweg und ohne
  Rückweg, denn Homebrew hebt keine alte Version auf.

Die App darf dabei nicht laufen. macOS prüft die neue Version beim ersten Start noch einmal und
fragt, ob du sie öffnen willst; möglicherweise bittet macOS vorher um die Erlaubnis
„App-Verwaltung“ für LaunchKeeper. Abgelehnt werden laufende Apps, Apps anderer Benutzer,
Installationspakete, Feeds ohne Schlüssel und LaunchKeeper selbst.

Bei Apps, die sich selbst aktualisieren, aber über Homebrew installiert wurden, kennt Homebrew
oft nur die Version von damals. LaunchKeeper vergleicht deshalb mit der Version, die die App
selbst nennt, und sagt dazu, dass sie sich auch selbst aktualisiert.

### Das Protokoll im Hintergrund

Seit 1.8. Was oben steht, ist ein Blick auf **jetzt**: LaunchKeeper sucht, was in diesem
Augenblick zur App gehört. Zwei Dinge kann ein einzelner Blick nicht wissen — **seit wann** etwas
da ist, und **was eine App zurückgelassen hat, die es nicht mehr gibt**. Dafür gibt es das
Protokoll im Hintergrund.

Du schaltest es unter **Einstellungen › App-Protokoll** mit **Protokoll im Hintergrund führen**
ein. Dann startet ein kleiner Dienst bei der Anmeldung und läuft auch, wenn LaunchKeeper
geschlossen ist. Er gleicht ab

- einmal beim Start,
- sobald in einem der Ordner, in denen Apps ihre Dinge ablegen, ein **Name** dazukommt oder
  verschwindet — eine neue Einstellungsdatei, ein neuer Container, ein neuer Hintergrunddienst,
  eine neue App,
- und alle sechs Stunden.

Dass eine vorhandene Datei gespeichert wird, löst keinen Abgleich aus. Ein Abgleich dauert wenige
Sekunden. Was nur der Abgleich alle sechs Stunden bemerkt: eine App, die an Ort und Stelle
aktualisiert wurde, und Apps in Unterordnern der Programmordner.

Mit laufendem Protokoll zeigt die Ansicht mehr:

- Oben in der Detailspalte steht **Im Protokoll seit**.
- Jede Zeile unter **Gehört zur App** trägt eine Uhr mit einer von drei Angaben:

  | Angabe | Bedeutung |
  |---|---|
  | **Schon da, als die App ins Protokoll kam** | Der Eintrag war da, als das Protokoll die App zum ersten Mal sah — und die App war da schon länger installiert, oder das Protokoll hatte gerade länger als 36 Stunden nicht abgeglichen. Wann der Eintrag entstand, weiß niemand. |
  | **Seit die App neu dazukam** | Die App tauchte zwischen zwei Abgleichen auf, die höchstens 36 Stunden auseinanderlagen, und das Protokoll kannte sie vorher nicht — auch nicht an anderem Ort. Der Eintrag war beim ersten Abgleich danach da. |
  | **Später dazugekommen — zuerst gesehen …** | Der Eintrag steht seit diesem Abgleich bei der App. Meist, weil er im Betrieb entstand; es kann aber auch sein, dass ihn erst jetzt eine Regel der App zuordnet — etwa weil der Dienst inzwischen Festplattenvollzugriff hat oder eine andere App mit ähnlicher Kennung gelöscht wurde. |

- Ganz unten in der Liste erscheint **Gelöscht, mit Resten**: Apps, deren Bundle nicht mehr da
  ist, von denen aber noch etwas auf der Platte liegt. Die Detailspalte nennt die letzte Version,
  den früheren Ort, wann das Löschen bemerkt wurde, und jede Zeile, die beim letzten Abgleich noch
  existierte — mit Art, Regel und Stufe wie bei einer installierten App. Ein Rest gilt dabei nicht
  mehr als **sicher**, sobald er zwischendurch verschwunden war und wiederkam (die App kann ihn
  nicht angelegt haben) oder sobald eine installierte App ihn für sich beansprucht. Ist nichts mehr übrig, verschwindet die App
  aus der Liste.

Das Protokoll **rät nicht, wer eine Datei geschrieben hat**. Ein Eintrag steht darin, weil eine
der Regeln oben ihn der App zuordnet; das Datum sagt, seit wann das so ist. „Zuerst gesehen“
heißt deshalb genau das: Der Abgleich hat den Eintrag zu diesem Zeitpunkt zum ersten Mal
gefunden — entstanden sein kann er bis zu sechs Stunden früher, oder länger, wenn der Mac aus
oder der Dienst abgeschaltet war.

**Zustand** in den Einstellungen sagt, wie es dem Dienst geht:

| Zustand | Bedeutung |
|---|---|
| aus | Der Dienst ist nicht eingeschaltet. |
| läuft | Der Dienst ist da und aktuell. |
| eingeschaltet, noch keine Rückmeldung | Gerade eingeschaltet — nach einigen Sekunden **Neu prüfen** —, oder der Dienst läuft nicht mehr. |
| wartet auf deine Freigabe in den Systemeinstellungen | Unter Systemeinstellungen › Allgemein › Anmeldeobjekte & Erweiterungen ist „LaunchKeeper“ abgeschaltet. |
| läuft noch in der älteren Version … | Nach einem Update der App läuft noch der alte Dienst. LaunchKeeper startet ihn beim Öffnen neu; **Dienst neu starten** tut es von Hand. |

macOS meldet beim Einschalten, dass LaunchKeeper ein Hintergrundobjekt hinzugefügt hat, und führt
den Dienst unter den Anmeldeobjekten als „LaunchKeeper“. Er steht auch in LaunchKeepers eigenem
Inventar. Was der Dienst darf und was nicht, steht in
[Kapitel 9](09-sicherheit-und-datenschutz.md#der-protokoll-dienst). Die Kommandozeile liest und
führt dasselbe Protokoll: `launchkeeper ledger`.

## App-Reste

Löscht man eine App, bleiben ihre Einstellungen, Caches und Daten in `~/Library` (und manchmal in
`/Library`) liegen. Diese Ansicht sucht sie.

Beim ersten Öffnen prüft LaunchKeeper, welche Apps **wirklich** weg sind — in den
Programme-Ordnern, bei LaunchServices und bei Spotlight („Prüfe, welche Apps wirklich weg sind —
LaunchServices, Spotlight, App-Ordner …“). Das dauert etwa eine halbe Minute. Bis dahin zeigt die
[Übersicht](#übersicht) unter **Zustand** die Kachel **App-Reste** mit „?“ (seit 1.6); ein Klick
darauf öffnet diese Ansicht.

Jede Zeile nennt die Bundle-ID, die Größe und das Urteil. Gezeigt wird zunächst nur, was
nachweislich zu einer gelöschten App gehört (Urteil `gone`, orange).

### Urteil und Begründung

In der Detailspalte steht das Urteil mit seiner Begründung:

| Überschrift | Urteil |
|---|---|
| „Reste einer gelöschten App“ | die App ist nicht mehr installiert — mit den Belegen dafür und dem, woran man erkennt, dass es eine App war |
| „Daten einer installierten App“ | die App ist noch da, mit dem Grund |
| „Nicht sicher zuzuordnen“ | das Urteil ist unsicher, etwa weil eine andere App desselben Herstellers noch installiert ist |
| „Daten eines Werkzeugs oder Frameworks“ | keine App gefunden — aber nichts zeigt, dass es je eine App war |

Die Hürde ist absichtlich hoch: Antwortet Spotlight nicht, heißt das „unsicher“, nie „weg“. Und
ohne Spuren einer echten App (Sandbox-Container, gespeicherter Fensterzustand, typische
Einstellungen grafischer Apps) gilt ein Ordner nicht als App-Rest.

**Auch vorhandene/unklare zeigen** in der Symbolleiste listet zusätzlich alles, was nicht
eindeutig weg ist — nützlich, wenn du wissen willst, warum etwas **nicht** angeboten wird.
**Alle ankreuzen** (seit 1.6, ⇧⌘A) kreuzt auch dann nur die Apps an, die wirklich weg sind.

**Neu prüfen** sucht die App-Reste noch einmal. Das Inventar liest es nicht neu ein; dafür ist
**Neu einlesen** (⌘R) da.

### In die Quarantäne verschieben

Bei einer gelöschten App steht unter den nächsten Schritten **In die Quarantäne verschieben**:
Einstellungen, Caches und App-Daten wandern in die Quarantäne und lassen sich zurückholen, falls
die App zurückkommt. Darunter steht jeder einzelne Pfad mit **… im Finder zeigen**.

> Liegen Reste auch in `/Library`, braucht das Verschieben Administratorrechte. Diese Aktion führt
> die App selbst nicht mit Administratorrechten aus; das Blatt nennt dann den Befehl für das
> Terminal ([Kapitel 5](05-eintraege-aendern.md)).

> **Daten in `~/Library/Containers` brauchen den Festplattenvollzugriff.** macOS schützt die Daten
> anderer Apps in ihren Behältern, auch wenn die App gelöscht ist. Ohne Festplattenvollzugriff für
> LaunchKeeper verweigert macOS das Verschieben; seit 1.3 zeigt der Plan das vorher an, und es wird
> nichts verschoben. Abhilfe:
> Systemeinstellungen › Datenschutz & Sicherheit › Festplattenvollzugriff → LaunchKeeper einschalten
> (oder mit **+** hinzufügen), LaunchKeeper neu starten, erneut versuchen. Einzelheiten in
> [Kapitel 5](05-eintraege-aendern.md#app-reste-und-der-festplattenvollzugriff).

## Quarantäne

Alles, was LaunchKeeper wegnimmt, landet hier — **verschoben, nicht gelöscht**. Seit 1.2.1 ist
die Ansicht eine Liste mit Auswahl wie die anderen: Jede Zeile ist ein **Eintrag** der Quarantäne
mit einem Häkchen (bei jedem Eintrag, der noch Dateien hält — seit 1.12.1), dem Titel —
Paket, Bundle-ID der App oder Eintrag —, darunter der Art („App-Reste“, „Paket deinstalliert“,
„Eintrag entfernt“), rechts dem Zustand, der Größe (seit 1.5) und dem Datum.

Die **Größe** (seit 1.5) ist der Platz, den der Eintrag auf der Festplatte belegt, etwa „4 MB“ —
das, was **Endgültig löschen** höchstens freigibt. Solange gemessen wird, steht dort „…“; leere
und wiederhergestellte Einträge zeigen keine Größe. „mind. 3 MB“ heißt: Ein Teil des Eintrags
ließ sich nicht lesen. Das kommt nur in der Quarantäne des Systems vor und nur, solange das
Hilfsprogramm nicht aushilft. In der Einleitung über der Liste steht die Summe: „N Einträge
belegen“ und der Platz.

Die Abschnitte richten sich danach, was ein Eintrag **jetzt** enthält — LaunchKeeper sieht auf der
Festplatte nach, nicht im Stand des Manifests:

- **Fällig — älter als N Tage (Größe)** (seit 1.5) — Einträge, die älter sind als die
  eingestellte Frist und noch Dateien enthalten; sie stehen nur hier. Ein Vorschlag, mehr nicht:
  LaunchKeeper löscht nichts von selbst.
- **In der Quarantäne** — alle Pfade liegen dort.
- **Unvollständig — nur ein Teil kam an** — „N von M Pfaden“; der Rest blieb an seinem Ort.
- **Leer — nichts verschoben** — Versuche, bei denen macOS schon den ersten Schritt verweigert hat.
- **Wiederhergestellt** — die Dateien sind zurück.

Ein Klick auf eine Zeile zeigt rechts die Detailspalte: Titel, **Art**, **Zustand**, **Angelegt**
(seit 1.5 mit dem Alter, etwa „· 104 Tage alt“), **Größe** (seit 1.5),
**Ablage** („deine Quarantäne“ oder „Quarantäne des Systems (Hilfsprogramm)“), einen Satz, was der
Zustand bedeutet, bei fälligen Einträgen in Orange „Älter als N Tage — zum Löschen vorgeschlagen.
Von selbst wird nichts gelöscht.“, unter **Pfade** jeden ursprünglichen Pfad mit einem Symbol, ob er in der
Quarantäne liegt, gegebenenfalls „Paketbeleg vergessen — Kopie liegt in der Quarantäne“, unter
**Begründung** die Belege (bei App-Resten etwa, warum die App als gelöscht gilt), und die Knöpfe:

- **Wiederherstellen…** — öffnet das Blatt mit dem Plan, wie bei jeder Aktion
  ([Kapitel 5](05-eintraege-aendern.md)). Wiederherstellen überschreibt nie: Steht am alten Ort
  inzwischen etwas Neues, wird dieser Pfad übersprungen und genannt. Fehlt bei leeren und
  wiederhergestellten Einträgen.
- **Im Finder zeigen** — öffnet den Ordner des Eintrags.
- **Endgültig löschen…** (seit 1.2) — öffnet das Blatt mit dem Plan; danach gibt es
  keinen Rückweg. Mehr dazu unten.

Direkt über der Liste steht seit 1.13 die **Aktionsleiste** — vorher standen diese Knöpfe in der
Symbolleiste des Fensters, weit weg von den Zeilen. Sind Häkchen gesetzt, zeigt eine zweite
Zeile „N markiert“ mit **Wiederherstellen (n)**, **Endgültig löschen (n)** und **Markierung
aufheben**; n zählt, zu wie vielen der Markierten die Aktion passt. Beide legen nur in die
Warteschlange. Dieselben Aktionen bietet der **Rechtsklick** auf eine Zeile
([Kapitel 8](08-quarantaene-und-rueckwege.md#aktionsleiste-und-rechtsklick)).

In der Aktionsleiste:

- **Alle ankreuzen (N)** (seit 1.6, ⇧⌘A) — setzt das Häkchen bei allen Einträgen, die eines
  haben und noch nicht in der Warteschlange stehen. Rechts stehen dann **Aus der Quarantäne
  wiederherstellen** und **Endgültig löschen**
  ([Kapitel 8](08-quarantaene-und-rueckwege.md#mehrere-einträge-über-die-warteschlange-löschen)).
- **Fällige löschen… (N)** (seit 1.5) — nur, wenn etwas fällig ist. Nach einer Rückfrage, die
  nennt, wie viel Platz höchstens frei wird, löscht es die fälligen Einträge endgültig — ohne
  Rückweg. Mehr dazu unten.
- **Leere Einträge entfernen (N)** (seit 1.2.1) — nur, wenn **deine** Quarantäne leere Einträge
  hat. Nach einer Rückfrage löscht es die Einträge, in denen keine Datei liegt, unter deinem Namen
  und ohne Touch ID; danach steht dort „N leere Einträge entfernt.“ Leere Einträge der Quarantäne
  des Systems bleiben stehen — die löschst du einzeln.

In der Symbolleiste bleibt:

- **Neu laden** — liest die Quarantäne neu und misst die Größen erneut, etwa nachdem du im
  Terminal etwas geändert hast.

Mehr in [Kapitel 8](08-quarantaene-und-rueckwege.md#die-ansicht-quarantäne).

### Zwei Quarantänen

App und Kommandozeile teilen sich die Quarantäne. Es gibt davon zwei:

| Ort | Was dort liegt |
|---|---|
| `~/Library/Application Support/launchkeeper/quarantine` | was die App ohne Administratorrechte weggenommen hat, und was die Kommandozeile dort ablegt |
| `/Library/Application Support/launchkeeper/quarantine` | was das Hilfsprogramm weggenommen hat; der Ordner gehört root |

Die Ansicht zeigt beide zusammen. Wiederherstellen aus der zweiten läuft über das Hilfsprogramm
und fragt nach Touch ID.

> Einen Eintrag in **deiner** Quarantäne, der Dateien außerhalb deines Benutzerordners bewegt hat
> — meist mit der Kommandozeile angelegt —, stellt das Hilfsprogramm nicht wieder her: Es setzt
> nur zurück, was es selbst verwahrt. Statt **Wiederherstellen…** steht dann ein Satz dazu,
> darunter „Wiederherstellen nur im Terminal:“ und der Befehl (`launchkeeper quarantine restore …
> --apply`) mit **Befehl kopieren**. Sein Kästchen in der Liste
> (seit 1.12.1) gilt nur für **Endgültig löschen**.

### Endgültig löschen

Endgültig löschen ist die einzige echte Löschung in der App. Am einzelnen Eintrag geht es
mit **Endgültig löschen…** in der Detailspalte; fällige Einträge lassen sich seit 1.5 nach einer
Rückfrage in einem Zug löschen (siehe unten), angekreuzte seit 1.6 über die Warteschlange, die
vor dem Lauf noch einmal nachfragt
([Kapitel 8](08-quarantaene-und-rueckwege.md#mehrere-einträge-über-die-warteschlange-löschen)).
Das Blatt des einzelnen Eintrags zeigt erst den Plan: einen Schritt, der den
Ordner des Eintrags löscht, und wie viele Pfade dabei verschwinden. Darüber steht rot
„Nicht wiederherstellbar: Die Dateien dieses Eintrags werden gelöscht, nicht in den Papierkorb
gelegt. Es gibt danach keinen Rückweg.“ Ausgeführt wird nur mit einem Klick auf **Endgültig
löschen**; die Eingabetaste löst ihn nicht aus.

Einträge des Hilfsprogramms löscht das Hilfsprogramm, mit Touch ID bei jedem Mal. Deine eigenen
löscht die App ohne Administratorrechte — es sei denn, darin liegen Dateien, die nur root löschen
darf; dann nennt das Blatt den Befehl für das Terminal:

```bash
launchkeeper quarantine purge <name>          # zeigt nur den Plan
launchkeeper quarantine purge <name> --apply  # löscht wirklich
```

Welcher Eintrag wohin gehört, steht in [Kapitel 8](08-quarantaene-und-rueckwege.md#endgültig-löschen),
zur Kommandozeile in [Kapitel 10](10-kommandozeile.md).

### Fällige Einträge

Seit 1.5 schlägt LaunchKeeper alte Einträge zum Löschen vor. Ein Eintrag ist **fällig**, wenn er
älter ist als die eingestellte Frist und noch Dateien enthält. Fällige Einträge stehen ganz oben
im Abschnitt **Fällig — älter als N Tage (Größe)** und in keinem anderen.

> **Ein Vorschlag, mehr nicht.** LaunchKeeper löscht nichts von selbst — auch nicht, wenn ein
> Eintrag noch so alt ist.

**Fällige löschen… (N)** in der Symbolleiste fragt erst nach: „N fällige Einträge endgültig
löschen?“, dazu „Das gibt bis zu X frei.“ und „Die Dateien sind danach weg — ohne Rückweg.“
Erst ein Klick auf **Endgültig löschen** führt aus. Die Rückfrage gilt für genau die Einträge,
die beim Klick auf den Knopf fällig waren; was beim Bestätigen nicht mehr fällig oder nicht mehr
da ist, wird übersprungen. Deine eigenen Einträge löscht die App selbst, ohne Touch ID; für die
Einträge der Quarantäne des Systems fragt macOS **einmal** nach Touch ID oder Passwort — für
alle zusammen. Danach steht unter der Einleitung, was geschehen ist, etwa „N Einträge endgültig
gelöscht. Bis zu X frei.“

Nicht dabei sind Einträge deiner Quarantäne, die nur root löschen darf — sie bleiben unter
**Fällig** stehen, zählen aber nicht am Knopf und gehen einzeln im Terminal — und Einträge des
Systems, solange das Hilfsprogramm nicht eingerichtet oder nicht aktuell ist. Die Rückfrage nennt
beides („Nicht dabei (N): …“).

Die Frist stellst du unter Einstellungen › **Quarantäne** › **Zum Löschen vorschlagen** ein: nach
30, 60, 90 (Standard), 180 oder 365 Tagen oder **nie**. „nie“ schaltet den Vorschlag ab. Die
Einstellung gilt auch für die Kommandozeile. Einzelheiten in
[Kapitel 8](08-quarantaene-und-rueckwege.md#fällige-einträge-in-einem-zug-löschen).

## Beobachtung

Die Beobachtung meldet, wenn etwas Neues automatisch starten will oder sich ein Eintrag ändert —
auf Wunsch auch mit geschlossenem Fenster. Die Zahl hinter **Beobachtung** in der Seitenleiste
zählt die neuen und geänderten Einträge, die nicht von LaunchKeeper selbst stammen. Wie du sie einschaltest und was sie meldet, steht in
[Kapitel 7](07-beobachtung.md).

## Warteschlange

In jeder Ansicht haben die Zeilen ein Häkchen. Markierst du welche, steht oben auf der
Detailspalte das **Auswahlfeld** („N markiert“) mit **Zur Warteschlange hinzufügen** und den
passenden Aktionen; **Markierung aufheben** nimmt die Häkchen wieder weg. **Alle ankreuzen**
(seit 1.6, ⇧⌘A) in der Symbolleiste setzt die Häkchen aller Zeilen, die die Ansicht gerade
zeigt. In der Warteschlange
rechnest du alles mit **Plan prüfen** durch und führst es mit **Alle ausführen** aus — mit einer einzigen Touch-ID-Abfrage für den ganzen Lauf. Die
Zahl hinter **Warteschlange** zählt die offenen Einträge. Alles Weitere in
[Kapitel 6](06-die-warteschlange.md).

## Verlauf

Seit 1.4. Der Verlauf führt auf, was LaunchKeeper wirklich ausgeführt hat: jede Aktion aus der
App, jede über das Hilfsprogramm und jede, die du im Terminal mit `--apply` gestartet hast. Pläne
ohne Ausführung stehen nicht darin. Der Verlauf beginnt mit dem Update auf 1.4 — was davor lief,
steht nur im Protokoll ([Kapitel 10](10-kommandozeile.md#was-app-und-kommandozeile-teilen)).

Die Liste ist nach Tagen gegliedert, der jüngste oben. Jede Zeile zeigt ein Symbol für das
Ergebnis, die Aktion, das Ziel und die Uhrzeit:

| Symbol | Ergebnis | Bedeutung |
|---|---|---|
| grüner Haken | **ausgeführt** | gelaufen und danach überprüft |
| rotes Achteck | **fehlgeschlagen** | gestartet, aber ein Schritt oder die Überprüfung schlug fehl |
| orange Hand | **verweigert** | nichts geändert — eine Sperre, die Vorab-Prüfung oder du selbst hast es angehalten |

Über der Liste stehen drei Auswahlfelder: der **Zeitraum** (7 Tage, 30 Tage, 90 Tage, 12 Monate,
Alles — Standard 30 Tage), die **Aktion** und das **Ergebnis**. **Neu laden** in der
Symbolleiste liest die Dateien erneut, etwa nach einem Lauf im Terminal.

Die Detailspalte einer Zeile nennt Ziel, Ergebnis, Zeit und **Ausgeführt von** (App,
Hilfsprogramm oder Terminal). Bei einem Fehlschlag oder einer Ablehnung steht dort die Meldung
und, wo LaunchKeeper die Ursache kennt, was du tun kannst. Hat die Aktion etwas in die Quarantäne
gelegt oder einen Quarantäne-Eintrag betroffen, führt **In der Quarantäne zeigen** dorthin; gibt
es den Eintrag nicht mehr, steht das da. **Im Inventar zeigen** erscheint, solange der Eintrag
noch im Inventar ist.

Eine abgebrochene Touch-ID-Abfrage ist kein Lauf und steht nicht im Verlauf — ebenso wenig ein
Eintrag, vor dem du die Warteschlange angehalten hast. Aktionen, die du im Terminal als root
startest (`sudo launchkeeper …`), werden nicht eingetragen; die Kommandozeile sagt das dann.

### Wo der Verlauf liegt und wie lange er bleibt

```
~/Library/Application Support/launchkeeper/history/
```

Dort liegt je Monat eine Datei (`2026-12.jsonl`), eine Zeile je Aktion, nur für dich lesbar. App
und Kommandozeile schreiben in dieselben Dateien. Das Hilfsprogramm schreibt nicht in deinen
Benutzerordner; was es ausgeführt hat, trägt die App ein.

Aufbewahrt werden **12 Monate**. Unter Einstellungen › **Verlauf** › **Aufbewahren** stellst du
3, 6, 12 oder 24 Monate oder **unbegrenzt** ein. Ältere Monate werden als Ganzes gelöscht — beim
Ändern der Einstellung sofort, sonst zum Monatswechsel. Würde eine kürzere Einstellung Monate
löschen, fragt LaunchKeeper vorher und nennt den Zeitraum. Die Quarantäne und ihre Einträge bleiben
davon unberührt.

## Weiter

- [Kapitel 4 — Das Hilfsprogramm einrichten](04-das-hilfsprogramm.md)
