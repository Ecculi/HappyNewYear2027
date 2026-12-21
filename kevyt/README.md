# Kevyt versio

Kokeilu: sama ilotulitus, mutta pelimoottorista on jätetty pois 3D, fysiikka,
navigointi ja muut osat, joita sivu ei käytä. Tarkoitus on pienentää latausta.

- `moottori.py`: Godotin käännösasetukset. Uusi moottorin osa pitää lisätä tänne,
  jos peli alkaa käyttää sitä.
- Käännös: `.github/workflows/kevyt.yml`, joka ajetaan haarassa `kevyt-kokeilu`.
  Valmis sivu tulee ajon liitteeksi `kevyt-sivu`; julkaistuun sivuun se ei koske.
