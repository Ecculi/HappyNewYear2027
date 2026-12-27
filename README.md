# Hyvää uutta vuotta 2027

Selaimessa toimiva ilotulitustervehdys (Godot 4.7, GDScript). Kirjoita teksti, niin
ilotulitus paljastaa sen mustana siluettina. Edessä räjähtävien rakettien pallot
osuvat kirjaimiin ja hajoavat sirpaleiksi. Ilman tekstiä näkyy pelkkä ilotulitus.

- Aloitusnäytön kieli vaihtuu lipusta: suomi, ruotsi, englanti, puola, viro, norja,
  tanska, saksa, ranska, espanja tai ukraina.
- Tekstissä voi käyttää emojeja. Ne piirretään mustina viivakuvina, joiden läpi
  ilotulitus näkyy.
- **Klikkaus tai kosketus** ampuu lisäraketin siihen kohtaan.
- **Pohjassa pitäminen** lataa rakettia: osoittimen ympärille kerääntyy kipinöitä, ja mitä
  pidempään painaa, sitä isompi räjähdys. Täysi lataus vie vajaat kolme sekuntia ja välähtää
  merkiksi. Ladatun raketin voi myös vetää lentoon.
- **Veto** hiirellä tai sormella ampuu raketin, joka lentää piirretyn viivan alusta loppuun
  ja räjähtää siellä. Mitä nopeammin viivan piirtää, sitä kovempaa raketti lentää ja sitä
  pidemmälle räjähdyksen tähdet jatkavat lentosuuntaan.
- Harvakseltaan nousee raketti, joka räjähtää sydämeksi tai pyöriväksi spiraaliksi.
- Harvinaisempia numeroita ovat hopeinen vesiputous, joka valuu kirjainten yläreunasta,
  maapatteri, joka ampuu komeettoja viuhkana vasemmalta oikealle ja takaisin, perhoseksi
  tai lumihiutaleeksi räjähtävä raketti sekä hyrrä, joka sinkoaa kipinöitä ja sammuu hitaasti.
- Hyvin harvoin nousee suutari: se vain pihahtaa ja putoaa, mutta räjähtää sekunnin päästä
  jättimäisenä.
- Välillä taivaan poikki lentää kierteellä sivuttain raketteja, joista tihkuu kimaltavia
  tulipalloja: yksin, ristiin, kaksoiskierteenä tai kolmen parvena.
- Noin puolet raketeista on erikoispommeja oikeiden mallien mukaan: palmu, kamuro,
  risteilijä, strobo, värinvaihtaja, kalaparvi, hevosenhäntä, Saturnus ja monipommi.
- Osasta raketeista jää savuvana, joka erottuu räjähdysten valossa ja hajoaa tuuleen.
- Osassa raketeista valopallot palavat pitkään ja valuvat hitaasti alas.
- Tasaminuutin lähestyessä taivas hiljenee, ja kellon sekuntien osuessa nollaan
  suuri kultavanainen raketti räjähtää. Räjähdyksen pallot vaihtavat hetken päästä väriä,
  joka kerta eri väriin.
- Tasatunnein kolme rakettia kohtaa keskellä, ja jättiräjähdys päättyy tuntia näyttävään
  kellotauluun.
- Vuodenvaihteessa on oma ohjelma katsojan paikallisen kellon mukaan. Viimeisen tunnin
  aikana raketteja nousee yhä tiheämmin. Viimeiset kymmenen sekuntia lasketaan tähdistä
  tehdyin numeroin, vanhan vuoden luku hajoaa keskiyöllä kipinöiksi ja kipinät
  kokoontuvat uudeksi vuosiluvuksi. Sitä seuraa parin minuutin loppuhuipennus.
- Joka 12. minuutti (0, 12, 24, …) taivaalle nousee puna-vihreiden ja pinkki-oranssien
  rakettien sarja syvänsinistä taustaa vasten.
- Joka viides minuutti taivaalla tapahtuu jotain: vuorotellen syttyvät hitaasti
  revontulet (0, 10, 20, …) ja alkaa hiljainen lumisade (5, 15, 25, …). Kumpikin
  kestää 1–2 minuuttia. Satunnaisesti, keskimäärin joka neljännellä kerralla, ne
  tulevat yhtä aikaa.
- Lumisateessa lunta kertyy kirjainten päälle ja reikiin, ja se sulaa sateen jälkeen.
- Osa kipinöistä kimpoilee kirjaimista ja jää hehkumaan niiden päälle ja koloihin.
- Joulupukki lentää tekstin yläpuolelta 45–90 sekunnin välein ja vilkuttaa.
  Kun häntä klikkaa tai oma raketti räjähtää hänen lähellään, reestä putoaa lahjoja, jotka räjähtävät pieniksi ilotulituksiksi.
- Ilotulituksen aikana sivun osoite on linkki, joka avaa saman tervehdyksen suoraan;
  **Kopioi linkki** kopioi sen. Sivun päivittäminen palaa tekstin syöttöön.
  Teksti on vain koodattu linkkiin, ei salattu.
- **Ctrl+Enter** aloittaa, **Esc** palaa tekstin syöttöön.

## Testaus

Esityksen aikana ei näy nappeja. Lisää osoitteeseen `?debug` ennen `#`-merkkiä, niin yläreunaan
tulevat linkin kopiointi, mykistys ja uusi teksti sekä testinapit: yksi laukaisee ja piilottaa
revontulet, toinen lumisateen, ja muut näyttävät tasatunnin räjähdyksen, vuodenvaihteen
ohjelman, 12 minuutin raketit, kierreraketit, hymynaaman, vesiputouksen, maapatterin,
perhosen tai lumihiutaleen, hyrrän, suutarin ja joulupukin.
Editorista ajettaessa napit näkyvät aina.

## Julkaisu

Jokainen push `main`-haaraan vie projektin webiin ja julkaisee sen
(`.github/workflows/pages.yml`). Kertaalleen tarvitaan asetus
**Settings → Pages → Source: GitHub Actions**.

Paikallinen web-vienti vaatii tavallisen Godotin (ei .NET-versiota) ja sen vientipohjat.
Muokkaus ja ajo editorissa onnistuvat kummallakin.

## Rakenne

| Tiedosto | Sisältö |
| --- | --- |
| `scripts/fireworks.gd` | Raketit, räjähdykset, törmäykset tekstiin |
| `scripts/corkscrew.gd` | Kierteellä sivuttain lentävät raketit |
| `scripts/shells.gd` | Erikoispommit |
| `scripts/midnight.gd` | Vuodenvaihteen lähtölaskenta ja loppuhuipennus |
| `scripts/showpieces.gd` | Vesiputous, maapatteri, perhonen ja lumihiutale, hyrrä ja suutari |
| `scripts/santa.gd` | Joulupukin lento ja vilkutus |
| `scripts/gifts.gd` | Reestä putoavat lahjat |
| `scripts/aurora.gd`, `shaders/aurora.gdshader` | Revontulet (RuneDraughtin taivaasta) |
| `scripts/ballistics.gd` | Lentoradan kaavat: painovoima ja ilmanvastus |
| `shaders/stars.gdshader` | Samat kaavat näytönohjaimella, pallot ja hännät |
| `shaders/sky.gdshader` | Räjähdysten valaisema savu tekstin takana |
| `tools/generate_sounds.py` | Luo äänitiedostot |
| `moottori/` | Asetukset, joilla sivun kevyt pelimoottori käännetään |
| `tools/write_licenses.gd` | Kokoaa sivun lisenssitiedot julkaisun yhteydessä |
| `tests/test_logic.gd` | Testit: `godot --headless --path . --script tests/test_logic.gd` |

## Lisenssi

Projekti on [MIT-lisensoitu](LICENSE). Godotin ja fontin lisenssit: [THIRD_PARTY.md](THIRD_PARTY.md).
