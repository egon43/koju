# Koju

Üks nupp: kiireim tee ühistranspordiga sinu sihtkohta (kodu, hotell või mis tahes koht). iOS 17+, SwiftUI.

## Käivitamine

Ava `Koju.xcodeproj` Xcode'is (26+), vali simulaator ja vajuta ▶︎.
Päris telefonis kasutatakse Giffi OÜ tiimi (sihtmärgid `Koju` ja `KojuWidgets`).
Mõlemad kasutavad App Groupi `group.ee.giffi.koju` (sihtkoht, keel ja viimane asukoht on vidinaga jagatud).
Rakenduse käivitamiseks vali Xcode'is skeem **Koju**, mitte KojuWidgets.

Testid: `⌘U` või

```sh
xcodebuild test -project Koju.xcodeproj -scheme Koju -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

Debug-build'is käivitusargument `-goHome` vajutab suurt nuppu automaatselt (simulaatoris testimiseks).

## Ülesehitus

| Kaust | Sisu |
|---|---|
| `Koju/` | Rakendus: vaated, asukoht, teekonna arvutus, teavitused |
| `KojuWidgets/` | Vidin (sihtkoht, millal minna, millal kohal) ja Live Activity |
| `Shared/` | Mõlemas sihtmärgis: teekonna otsing ja mudel, sihtkoht, keel, disain, tõlked |
| `KojuTests/` | Ühiktestid (Swift Testing), päris Transitouse vastus `Fixtures/` all |

Voog: `GoHomeModel` → asukoht (`LocationProvider`) → teekond (`TripPlanner.find` → `TransitousClient`) →
lihtne vastus → juhendamine (`TripGuide`: Live Activity + teavitused). Vidin teeb ühe päringu ja koostab sellest `TripPlanner.schedule`-iga kuni tunni ajakava.

## Andmed

- **Teekonnad:** [Transitous](https://transitous.org) (MOTIS), mis kasutab Eesti avalikku GTFS-i (peatus.ee). Tasuta, kogukonna teenus
  avatud lähtekoodiga mitteärilistele äppidele ([reeglid](https://transitous.org/api/)). Seepärast küsib vidin teed harva: üks päring katab kuni tunni väljumised.
  Kui teed koodist oma äpi, muuda `TransitousClient.userAgent` enda omaks.
- **Kohad ja aadressid:** Apple MapKit (`MKLocalSearchCompleter`), mis leiab ka kohti nime järgi ("Kosmos kino", "Mustakivi keskus") ja töötab üle maailma.
  Kui MapKit midagi ei leia, kasutatakse [In-AKS](https://aks.geoportaal.ee/inaks/generaator/)-i, Maa- ja Ruumiameti aadressiotsingut.
  Debug-build'is käivitusargument `-searchQuery "Kosmos kino"` täidab otsinguvälja.

## Lingid ja QR-koodid

| Link | Mida teeb |
|---|---|
| `koju://go` | Otsib tee sihtkohta (vidin, Action Button) |
| `koju://seadista?lat=59.4370&lon=24.7449&nimi=Hotel%20Telegraaf` | Pakub uue sihtkoha (nt hotelli QR-kood). Kasutaja kinnitab ühe nupuga. |

iPhone'i kaamera avab `koju://` QR-koodi otse, eraldi skannerit pole vaja.

## Teadaolevad piirangud

- Teavitused ("välju järgmises peatuses") on ajastatud sõiduplaani järgi. Reaalajas hilinemist need veel ei arvesta.
- Live Activity uueneb siis, kui rakendus on esiplaanil. Taustal uuendamiseks on vaja push-teavitusi või taustal asukohta.
- Bolti link avab rakenduse, aga sihtkohta kaasa ei anna.

## Litsentsid

Kood: [MIT](LICENSE).

Hanken Grotesk font: SIL Open Font License (`Shared/Fonts/HankenGrotesk-OFL.txt`).
Doodles: [Open Doodles](https://www.opendoodles.com), Pablo Stanley, CC0.
