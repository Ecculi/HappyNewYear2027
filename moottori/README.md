# Kevyt pelimoottori

Nettisivu käyttää itse käännettyä Godotia, josta on jätetty pois 3D, fysiikka,
navigointi ja muut osat, joita sivu ei käytä. Lataus on noin kolmanneksen pienempi
kuin Godotin valmiilla vientipohjalla.

- `asetukset.py`: Godotin käännösasetukset. Jos peli alkaa käyttää uutta moottorin
  osaa, se pitää lisätä tänne. Godotissa puute ei näy, vaan vasta nettisivulla.
- Moottori käännetään julkaisun yhteydessä (`.github/workflows`), kun nämä asetukset
  tai Godotin versio muuttuvat tai GitHubin välimuisti on tyhjentynyt. Se kestää noin
  yhdeksän minuuttia; muuten käytetään valmista.
