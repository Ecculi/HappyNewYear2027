# Hyvää uutta vuotta 2027

Selaimessa toimiva ilotulitustervehdys (Godot 4.7, GDScript). Kirjoita teksti, niin
ilotulitus paljastaa sen mustana siluettina. Edessä räjähtävien rakettien pallot
osuvat kirjaimiin ja hajoavat sirpaleiksi.

- **Klikkaus tai kosketus** ampuu lisäraketin siihen kohtaan.
- Harvakseltaan nousee raketti, joka räjähtää sydämeksi.
- Osassa raketeista valopallot palavat pitkään ja valuvat hitaasti alas.
- Tasaminuutin lähestyessä taivas hiljenee, ja kellon sekuntien osuessa nollaan
  suuri kultavanainen raketti räjähtää.
- Joka viides minuutti (0, 5, 10, …) syttyvät hitaasti revontulet, jotka kestävät
  1–2 minuuttia ja ovat joka kerta erilaiset.
- Joulupukki lentää tekstin yläpuolelta 45–90 sekunnin välein ja vilkuttaa.
- **Kopioi linkki** antaa osoitteen, joka avaa saman tervehdyksen suoraan.
  Teksti on vain koodattu linkkiin, ei salattu.
- **Ctrl+Enter** aloittaa, **Esc** palaa tekstin syöttöön.

## Testaus

Lisää osoitteeseen `?debug`, niin yläreunaan tulee nappi, joka laukaisee ja piilottaa
revontulet. Editorista ajettaessa nappi näkyy aina.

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
| `scripts/santa.gd` | Joulupukin lento ja vilkutus |
| `scripts/aurora.gd`, `shaders/aurora.gdshader` | Revontulet |
| `scripts/ballistics.gd` | Lentoradan kaavat: painovoima ja ilmanvastus |
| `shaders/stars.gdshader` | Samat kaavat näytönohjaimella, pallot ja hännät |
| `shaders/sky.gdshader` | Räjähdysten valaisema savu tekstin takana |
| `tools/generate_sounds.py` | Luo äänitiedostot |
| `tests/test_logic.gd` | Testit: `godot --headless --path . --script tests/test_logic.gd` |
