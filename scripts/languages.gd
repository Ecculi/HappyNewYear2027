class_name Languages
## The languages of the start screen. A new one needs a row here and a flag image.
## The year goes in the place of %d in the greeting.

const ALL: Array[Dictionary] = [
	{flag = preload("res://images/flags/fi.svg"), name = "Suomi",
			title = "Kirjoita tervehdyksesi", greeting = "Hyvää uutta vuotta %d!", start = "Aloita", licenses = "Lisenssit"},
	{flag = preload("res://images/flags/sv.svg"), name = "Svenska",
			title = "Skriv din hälsning", greeting = "Gott nytt år %d!", start = "Starta", licenses = "Licenser"},
	{flag = preload("res://images/flags/en.svg"), name = "English",
			title = "Write your greeting", greeting = "Happy New Year %d!", start = "Start", licenses = "Licences"},
	{flag = preload("res://images/flags/pl.svg"), name = "Polski",
			title = "Napisz swoje życzenia", greeting = "Szczęśliwego Nowego Roku %d!", start = "Rozpocznij", licenses = "Licencje"},
	{flag = preload("res://images/flags/et.svg"), name = "Eesti",
			title = "Kirjuta oma tervitus", greeting = "Head uut aastat %d!", start = "Alusta", licenses = "Litsentsid"},
	{flag = preload("res://images/flags/no.svg"), name = "Norsk",
			title = "Skriv din hilsen", greeting = "Godt nyttår %d!", start = "Start", licenses = "Lisenser"},
	{flag = preload("res://images/flags/da.svg"), name = "Dansk",
			title = "Skriv din hilsen", greeting = "Godt nytår %d!", start = "Start", licenses = "Licenser"},
	{flag = preload("res://images/flags/de.svg"), name = "Deutsch",
			title = "Schreibe deinen Gruß", greeting = "Frohes neues Jahr %d!", start = "Starten", licenses = "Lizenzen"},
	{flag = preload("res://images/flags/fr.svg"), name = "Français",
			title = "Écris ton message", greeting = "Bonne année %d !", start = "Commencer", licenses = "Licences"},
	{flag = preload("res://images/flags/es.svg"), name = "Español",
			title = "Escribe tu saludo", greeting = "¡Feliz año nuevo %d!", start = "Empezar", licenses = "Licencias"},
	{flag = preload("res://images/flags/uk.svg"), name = "Українська",
			title = "Напишіть своє привітання", greeting = "З Новим роком %d!", start = "Почати", licenses = "Ліцензії"},
]
