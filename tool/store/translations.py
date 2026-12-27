"""App Store listing text for Harf Kombo 1.2 (word languages: Turkish, English, German; karar 33).

Run to write docs/store/listing.json and check Apple's limits:
    python3 tool/store/translations.py
Limits: name 30, subtitle 30, promotionalText 170, keywords 100 (comma separated, no spaces after
commas), description 4000. Every description names the three word languages, so no store page
promises a language the game cannot be played in. Only facts true for the app: no forced ads (an ad
never starts on its own; one only plays after the player taps an optional bonus, karar 34), in-app
purchases are Harf Kombo Premium and two power-up packs, no account, plays offline. Never a verb that
asks anyone to watch an ad, and no 'video', in any language (karar 34). No competitor names, no
"best"/"#1" claims, no prices.
Screenshots per locale: the word language that fits the store language (tr -> tr, de-DE -> de,
everything else -> en), see docs/store/README.md.
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "store", "listing.json")

EN_DESCRIPTION = """Drop letter blocks onto an 8×8 grid. The moment a word forms from left to right or from top to bottom, its letters pop and the points roll in.

HOW TO PLAY
• Every block carries letters. Place it so it completes a word of 3 or more letters.
• Take the short word now, or set up a long one? An 8-letter word scores 6 times its letters.
• Two words in one move is a combo; words in a row build your streak multiplier.
• Keep space free on the grid: the game lasts as long as your next block fits.

FEATURES
• Play in English, German or Turkish: each has its own dictionary and letter mix. Switch in Settings.
• A new Daily Puzzle every day: everyone gets the same blocks, share your result without spoilers.
• Daily missions, a weekly goal and achievements; unlock themes, tile styles and boards as you level up.
• Word Book: every word you build, how often and when you first built it.
• Refresh, Joker and Hammer power-ups for tight spots.
• Plays offline, no account needed.
• No forced ads.
• Color-blind palette, left-handed layout, reduced motion and dynamic text size.

Word languages: English, German and Turkish.

Harf Kombo is free to play. Ads never start on their own: one only plays when you choose an optional bonus. Optional in-app purchases: Harf Kombo Premium and power-up packs."""

TR_DESCRIPTION = """Harfli blokları 8×8 ızgaraya sürükle. Soldan sağa ya da yukarıdan aşağıya bir kelime oluştuğu anda harfler patlar, puanlar yağar.

• Kısa kelimeyi şimdi mi alacaksın, yoksa uzun kelimeyi mi kovalayacaksın? 8 harfli bir kelime tam 6 kat puan getirir.
• Tek hamlede birden fazla kelime: kombo! Art arda kelimeler: seri çarpanı!
• Her gün yeni bir Günlük Bulmaca: herkes aynı blokları görür, sonucu spoiler vermeden paylaş.
• Günlük görevler, haftalık hedef ve başarımlar; seviye atladıkça açılan temalar, karo stilleri ve tahta zeminleri.
• Kelime Defteri: kurduğun her kelime, kaç kez ve ilk ne zaman kurduğunla birlikte kaydedilir.
• Yeni: Türkçenin yanında İngilizce ve Almanca da oynayabilirsin; her dilin kendi sözlüğü ve harf dağılımı var. Kelime dilini Ayarlar'dan seç.
• İnternetsiz oynanır, hesap açman gerekmez.
• Zorunlu reklam yok.
• Renk körlüğü paleti, sol el düzeni, hareketi azalt ve dinamik yazı boyutu desteği.

Kelime dilleri: Türkçe, İngilizce ve Almanca.

Harf Kombo ücretsizdir. Reklam asla kendiliğinden açılmaz; yalnızca isteğe bağlı bir bonusu sen seçtiğinde oynar. İsteğe bağlı uygulama içi satın almalar: Harf Kombo Premium ve güçlendirici paketleri.

Sözlükler: Türkçe Zemberek-NLP (Apache 2.0), İngilizce SCOWL ve 12dicts, Almanca german-wordlist ve FrequencyWords."""

DE_DESCRIPTION = """Setze Buchstabenblöcke auf ein 8×8-Feld. Sobald von links nach rechts oder von oben nach unten ein Wort entsteht, platzen seine Buchstaben und es hagelt Punkte.

SO WIRD GESPIELT
• Jeder Block trägt Buchstaben. Lege ihn so, dass ein Wort mit mindestens 3 Buchstaben entsteht.
• Das kurze Wort sofort oder lieber auf ein langes hinarbeiten? Ein Wort mit 8 Buchstaben zählt sechsfach.
• Zwei Wörter in einem Zug sind eine Kombo; Wörter in Folge bauen deinen Serien-Multiplikator auf.
• Halte das Feld frei: Das Spiel läuft, solange dein nächster Block passt.

FEATURES
• Spiele auf Deutsch, Englisch oder Türkisch: Jede Sprache hat ihr eigenes Wörterbuch und ihre eigene Buchstabenverteilung. Ä, Ö und Ü sind eigene Buchstaben, ß wird als SS gelegt.
• Jeden Tag ein neues Tagesrätsel: Alle bekommen dieselben Blöcke, teile dein Ergebnis ohne Spoiler.
• Tägliche Missionen, ein Wochenziel und Erfolge; schalte mit jedem Level Designs, Steinstile und Spielfelder frei.
• Wortsammlung: jedes Wort, das du gelegt hast, wie oft und wann zum ersten Mal.
• Power-ups für knifflige Momente: Neu mischen, Joker und Hammer.
• Offline spielbar, kein Konto nötig.
• Keine Zwangswerbung.
• Farbenblind-Palette, Linkshänder-Layout, reduzierte Bewegung und dynamische Schriftgröße.

Spielsprachen: Deutsch, Englisch und Türkisch.

Harf Kombo ist kostenlos. Werbung startet nie von selbst, sondern nur, wenn du einen optionalen Bonus wählst. Optionale In-App-Käufe: Harf Kombo Premium und Power-up-Pakete."""

EN = dict(
    name="Harf Kombo: Word Puzzle",
    subtitle="Place blocks, pop words",
    promotionalText="Now in English and German too! Drop letter blocks on the grid, build words across and down, chain combos and solve a new Daily Puzzle every day.",
    keywords="word,game,letters,block,spelling,vocabulary,daily,offline,brain,combo,grid,anagram,scramble",
    description=EN_DESCRIPTION,
)

T = {
    "en-US": EN,
    "en-GB": dict(EN, description=EN_DESCRIPTION.replace("Color-blind", "Colour-blind")),
    "en-CA": dict(EN, description=EN_DESCRIPTION.replace("Color-blind", "Colour-blind")),
    "en-AU": dict(EN, description=EN_DESCRIPTION.replace("Color-blind", "Colour-blind")),
    "tr": dict(
        name="Harf Kombo: Kelime Bulmaca",
        subtitle="Blokları diz, kelimeyi patlat",
        promotionalText="Artık İngilizce ve Almanca da var! Harfli blokları diz, yatay ve dikey kelimeler kur, kombo yap; her gün yeni bir Günlük Bulmaca seni bekliyor.",
        keywords="kelime,bulmaca,harf,türkçe,blok,kelimeoyunu,zeka,sözcük,oyunu,günlük,çevrimdışı,kombo,ızgara,beyin",
        description=TR_DESCRIPTION,
    ),
    "de-DE": dict(
        name="Harf Kombo: Wortspiel",
        subtitle="Blöcke setzen, Wörter knacken",
        promotionalText="Jetzt auch auf Deutsch! Setze Buchstabenblöcke, bilde Wörter waagerecht und senkrecht, lande Kombos und löse jeden Tag ein neues Tagesrätsel.",
        keywords="wort,wörter,buchstaben,rätsel,block,denkspiel,tagesrätsel,offline,gehirn,kombo,raster,deutsch",
        description=DE_DESCRIPTION,
    ),
    "fr-FR": dict(
        name="Harf Kombo: Jeu de mots",
        subtitle="Pose des blocs, forme des mots",
        promotionalText="Joue en anglais, en allemand ou en turc ! Pose des blocs de lettres sur la grille, forme des mots en ligne et en colonne, enchaîne les combos et relève le Défi du jour.",
        keywords="lettres,casse-tête,orthographe,vocabulaire,quotidien,hors ligne,cerveau,grille,anagramme,réflexion",
        description="""Pose des blocs de lettres sur une grille de 8×8. Dès qu'un mot se forme de gauche à droite ou de haut en bas, ses lettres éclatent et les points pleuvent.

COMMENT JOUER
• Chaque bloc porte des lettres. Place-le pour compléter un mot de 3 lettres ou plus.
• Prendre le mot court tout de suite ou préparer un mot long ? Un mot de 8 lettres rapporte 6 fois ses lettres.
• Deux mots en un coup font un combo ; des mots à la suite font grimper ton multiplicateur de série.
• Garde de la place sur la grille : la partie dure tant que ton prochain bloc rentre.

POINTS FORTS
• Joue en anglais, en allemand ou en turc : chaque langue a son propre dictionnaire et sa propre répartition de lettres. Change-la dans les Réglages.
• Un nouveau Défi du jour chaque jour : tout le monde reçoit les mêmes blocs, partage ton résultat sans spoiler.
• Missions quotidiennes, objectif hebdomadaire et succès ; débloque des thèmes, des styles de tuiles et des plateaux en montant de niveau.
• Carnet de mots : chaque mot que tu as formé, combien de fois et quand tu l'as formé pour la première fois.
• Bonus Mélange, Joker et Marteau pour les situations délicates.
• Jouable hors ligne, sans compte.
• Aucune pub imposée.
• Palette pour daltoniens, disposition pour gauchers, animations réduites et taille de texte dynamique.

Langues de jeu : anglais, allemand et turc.

Harf Kombo est gratuit. Une pub ne se lance jamais toute seule : elle ne s'affiche que si tu choisis un bonus facultatif. Achats intégrés facultatifs : Harf Kombo Premium et packs de bonus.""",
    ),
    "es-ES": dict(
        name="Harf Kombo: Puzle de palabras",
        subtitle="Coloca bloques, forma palabras",
        promotionalText="¡Juega en inglés, alemán o turco! Coloca bloques de letras en el tablero, forma palabras en horizontal y vertical, encadena combos y resuelve cada día un Puzle diario.",
        keywords="letras,juego,ortografía,vocabulario,diario,sin conexión,mente,combo,cuadrícula,anagrama,crucigrama",
        description="""Coloca bloques de letras en una cuadrícula de 8×8. En cuanto se forma una palabra de izquierda a derecha o de arriba abajo, sus letras estallan y llueven los puntos.

CÓMO SE JUEGA
• Cada bloque lleva letras. Colócalo de forma que complete una palabra de 3 letras o más.
• ¿Te quedas ya con la palabra corta o preparas una larga? Una palabra de 8 letras puntúa 6 veces sus letras.
• Dos palabras en un movimiento son un combo; palabras seguidas aumentan tu multiplicador de racha.
• Deja espacio libre en la cuadrícula: la partida dura mientras quepa tu siguiente bloque.

CARACTERÍSTICAS
• Juega en inglés, alemán o turco: cada idioma tiene su propio diccionario y su propia mezcla de letras. Cámbialo en Ajustes.
• Un nuevo Puzle diario cada día: todos reciben los mismos bloques; comparte tu resultado sin spoilers.
• Misiones diarias, un objetivo semanal y logros; desbloquea temas, estilos de fichas y tableros al subir de nivel.
• Libro de palabras: cada palabra que formas, cuántas veces y cuándo la formaste por primera vez.
• Potenciadores Renovar, Comodín y Martillo para los momentos difíciles.
• Se juega sin conexión y sin necesidad de cuenta.
• Sin anuncios obligatorios.
• Paleta para daltónicos, diseño para zurdos, movimiento reducido y tamaño de texto dinámico.

Idiomas de juego: inglés, alemán y turco.

Harf Kombo es gratis. Los anuncios nunca se abren solos: solo aparece uno cuando eliges un bonus opcional. Compras opcionales dentro de la app: Harf Kombo Premium y packs de potenciadores.""",
    ),
    "es-MX": dict(
        name="Harf Kombo: Juego de palabras",
        subtitle="Acomoda bloques, arma palabras",
        promotionalText="¡Juega en inglés, alemán o turco! Acomoda bloques de letras en el tablero, arma palabras en horizontal y vertical, encadena combos y resuelve cada día un Desafío diario.",
        keywords="letras,rompecabezas,ortografía,vocabulario,diario,sin internet,mente,combo,anagrama,crucigrama",
        description="""Acomoda bloques de letras en una cuadrícula de 8×8. En cuanto se arma una palabra de izquierda a derecha o de arriba abajo, sus letras explotan y llueven los puntos.

CÓMO SE JUEGA
• Cada bloque trae letras. Acomódalo de modo que complete una palabra de 3 letras o más.
• ¿Te quedas ahorita con la palabra corta o preparas una larga? Una palabra de 8 letras vale 6 veces sus letras.
• Dos palabras en una jugada son un combo; palabras seguidas aumentan tu multiplicador de racha.
• Deja espacio libre en la cuadrícula: la partida dura mientras quepa tu siguiente bloque.

CARACTERÍSTICAS
• Juega en inglés, alemán o turco: cada idioma tiene su propio diccionario y su propia mezcla de letras. Cámbialo en Configuración.
• Un nuevo Desafío diario cada día: todos reciben los mismos bloques; comparte tu resultado sin spoilers.
• Misiones diarias, una meta semanal y logros; desbloquea temas, estilos de fichas y tableros al subir de nivel.
• Libro de palabras: cada palabra que armas, cuántas veces y cuándo la armaste por primera vez.
• Potenciadores Renovar, Comodín y Martillo para los momentos difíciles.
• Se juega sin internet y sin necesidad de cuenta.
• Sin anuncios obligatorios.
• Paleta para daltónicos, diseño para zurdos, movimiento reducido y tamaño de texto dinámico.

Idiomas de juego: inglés, alemán y turco.

Harf Kombo es gratis. Los anuncios nunca se abren solos: solo aparece uno cuando eliges un bonus opcional. Compras opcionales dentro de la app: Harf Kombo Premium y paquetes de potenciadores.""",
    ),
    "it": dict(
        name="Harf Kombo: Puzzle di parole",
        subtitle="Piazza blocchi, crea parole",
        promotionalText="Gioca in inglese, tedesco o turco! Piazza blocchi di lettere sulla griglia, forma parole in orizzontale e verticale, concatena combo e risolvi il Puzzle del giorno.",
        keywords="lettere,gioco,ortografia,vocabolario,quotidiano,offline,cervello,combo,griglia,anagramma,cruciverba",
        description="""Posiziona blocchi di lettere su una griglia 8×8. Appena si forma una parola da sinistra a destra o dall'alto in basso, le sue lettere scoppiano e arrivano i punti.

COME SI GIOCA
• Ogni blocco porta delle lettere. Piazzalo in modo da completare una parola di almeno 3 lettere.
• Prendere subito la parola corta o prepararne una lunga? Una parola di 8 lettere vale 6 volte le sue lettere.
• Due parole in una mossa fanno una combo; parole di fila fanno salire il moltiplicatore di serie.
• Lascia spazio libero sulla griglia: la partita dura finché il prossimo blocco ci sta.

CARATTERISTICHE
• Gioca in inglese, tedesco o turco: ogni lingua ha il suo dizionario e la sua distribuzione di lettere. Cambiala nelle Impostazioni.
• Ogni giorno un nuovo Puzzle del giorno: tutti ricevono gli stessi blocchi, condividi il risultato senza spoiler.
• Missioni giornaliere, un obiettivo settimanale e traguardi; sblocca temi, stili delle tessere e tabelloni salendo di livello.
• Libro delle parole: ogni parola che hai formato, quante volte e quando l'hai formata la prima volta.
• Potenziamenti Rimescola, Jolly e Martello per i momenti difficili.
• Si gioca offline, senza account.
• Nessuna pubblicità forzata.
• Palette per daltonici, layout per mancini, movimento ridotto e dimensione del testo dinamica.

Lingue di gioco: inglese, tedesco e turco.

Harf Kombo è gratuito. La pubblicità non parte mai da sola: compare solo quando scegli un bonus facoltativo. Acquisti in-app facoltativi: Harf Kombo Premium e pacchetti di potenziamenti.""",
    ),
    "pt-BR": dict(
        name="Harf Kombo: Jogo de palavras",
        subtitle="Encaixe blocos, forme palavras",
        promotionalText="Jogue em inglês, alemão ou turco! Coloque blocos de letras no tabuleiro, forme palavras na horizontal e na vertical, faça combos e resolva o Desafio Diário todo dia.",
        keywords="letras,quebra-cabeça,ortografia,vocabulário,diário,offline,cérebro,combo,grade,anagrama,cruzadinha",
        description="""Coloque blocos de letras em uma grade 8×8. Assim que uma palavra se forma da esquerda para a direita ou de cima para baixo, as letras estouram e os pontos chovem.

COMO JOGAR
• Cada bloco tem letras. Encaixe-o de modo a completar uma palavra de 3 letras ou mais.
• Pegar a palavra curta agora ou preparar uma longa? Uma palavra de 8 letras vale 6 vezes as suas letras.
• Duas palavras em uma jogada formam um combo; palavras seguidas aumentam seu multiplicador de sequência.
• Mantenha espaço livre na grade: a partida dura enquanto o próximo bloco couber.

RECURSOS
• Jogue em inglês, alemão ou turco: cada idioma tem seu próprio dicionário e sua própria distribuição de letras. Troque nos Ajustes.
• Um novo Desafio Diário todo dia: todos recebem os mesmos blocos; compartilhe seu resultado sem spoilers.
• Missões diárias, uma meta semanal e conquistas; desbloqueie temas, estilos de peças e tabuleiros ao subir de nível.
• Livro de Palavras: cada palavra que você formou, quantas vezes e quando a formou pela primeira vez.
• Power-ups Renovar, Coringa e Martelo para os momentos difíceis.
• Funciona offline, sem precisar de conta.
• Sem anúncios obrigatórios.
• Paleta para daltônicos, layout para canhotos, movimento reduzido e tamanho de texto dinâmico.

Idiomas do jogo: inglês, alemão e turco.

Harf Kombo é gratuito. Os anúncios nunca abrem sozinhos: um anúncio só aparece quando você escolhe um bônus opcional. Compras opcionais no app: Harf Kombo Premium e pacotes de power-ups.""",
    ),
    "nl-NL": dict(
        name="Harf Kombo: Woordpuzzel",
        subtitle="Plaats blokken, maak woorden",
        promotionalText="Speel in het Engels, Duits of Turks! Zet letterblokken op het raster, vorm woorden horizontaal en verticaal, maak combo's en los elke dag een nieuwe Dagpuzzel op.",
        keywords="woordspel,letters,spelling,woordenschat,dagelijks,offline,brein,combo,raster,anagram,denkspel",
        description="""Zet letterblokken op een raster van 8×8. Zodra er van links naar rechts of van boven naar beneden een woord ontstaat, spatten de letters uiteen en stromen de punten binnen.

ZO SPEEL JE
• Elk blok bevat letters. Leg het zo dat het een woord van 3 of meer letters afmaakt.
• Pak je nu het korte woord of werk je toe naar een lang woord? Een woord van 8 letters levert 6 keer zijn letters op.
• Twee woorden in één zet is een combo; woorden achter elkaar bouwen je reeksvermenigvuldiger op.
• Houd ruimte vrij op het raster: het spel duurt zolang je volgende blok past.

FUNCTIES
• Speel in het Engels, Duits of Turks: elke taal heeft een eigen woordenboek en een eigen lettermix. Wissel in Instellingen.
• Elke dag een nieuwe Dagpuzzel: iedereen krijgt dezelfde blokken, deel je resultaat zonder spoilers.
• Dagelijkse missies, een weekdoel en prestaties; ontgrendel thema's, tegelstijlen en speelborden naarmate je in level stijgt.
• Woordboek: elk woord dat je hebt gemaakt, hoe vaak en wanneer voor het eerst.
• Power-ups Vernieuwen, Joker en Hamer voor lastige momenten.
• Offline speelbaar, geen account nodig.
• Geen verplichte advertenties.
• Kleurenblind-palet, indeling voor linkshandigen, minder beweging en dynamische tekstgrootte.

Speltalen: Engels, Duits en Turks.

Harf Kombo is gratis te spelen. Een advertentie start nooit vanzelf: er verschijnt er alleen een als je zelf een optionele bonus kiest. Optionele in-app-aankopen: Harf Kombo Premium en power-up-pakketten.""",
    ),
    "ja": dict(
        name="Harf Kombo: ワードパズル",
        subtitle="ブロックを置いて単語を消そう",
        promotionalText="英語・ドイツ語・トルコ語で遊べる！文字ブロックを盤面に置いて、横と縦に単語を作り、コンボをつなげよう。毎日新しいデイリーパズルも登場。",
        keywords="単語,英単語,文字,スペル,語彙,脳トレ,オフライン,デイリー,コンボ,アナグラム,言葉,クロスワード,暇つぶし,英語,頭の体操",
        description="""文字ブロックを8×8のマスに置こう。左から右、または上から下に単語ができた瞬間、文字がはじけてポイントが入ります。

遊び方
• どのブロックにも文字が書かれています。3文字以上の単語が完成するように置きましょう。
• 短い単語をすぐ取るか、長い単語を狙うか？8文字の単語は文字数の6倍のポイント。
• 1手で2つの単語ができればコンボ。続けて単語を作ると連続ボーナスの倍率が上がります。
• 盤面に空きを残そう：次のブロックが置ける限りゲームは続きます。

特徴
• 英語、ドイツ語、トルコ語でプレイ：言語ごとに専用の辞書と文字の配分があります。設定から切り替えられます。
• 毎日新しいデイリーパズル：全員に同じブロックが配られます。ネタバレなしで結果をシェアしよう。
• デイリーミッション、週間目標、実績。レベルアップでテーマ、タイルスタイル、盤面がアンロック。
• 単語帳：作ったすべての単語と、その回数、初めて作った日時を記録。
• ピンチを救うパワーアップ：リフレッシュ、ジョーカー、ハンマー。
• オフラインでプレイ可能、アカウント不要。
• 強制広告はありません。
• 色覚サポートパレット、左利き用レイアウト、動きの軽減、文字サイズの変更に対応。

ゲームの言語：英語、ドイツ語、トルコ語。

Harf Kombo は無料で遊べます。広告が勝手に始まることはなく、任意のボーナスを選んだときにだけ表示されます。任意のアプリ内課金：Harf Kombo Premium、パワーアップパック。""",
    ),
    "ko": dict(
        name="Harf Kombo: 단어 퍼즐",
        subtitle="블록을 놓고 단어를 터뜨리세요",
        promotionalText="영어, 독일어, 터키어로 즐기세요! 글자 블록을 판에 놓고 가로세로로 단어를 만들고 콤보를 이어가세요. 매일 새로운 데일리 퍼즐도 기다립니다.",
        keywords="단어게임,낱말,글자,철자,어휘,두뇌,오프라인,데일리,콤보,애너그램,영단어,십자말풀이,두뇌게임,영어",
        description="""글자 블록을 8×8 격자에 놓으세요. 왼쪽에서 오른쪽으로, 또는 위에서 아래로 단어가 만들어지는 순간 글자가 터지고 점수가 쏟아집니다.

게임 방법
• 모든 블록에는 글자가 있습니다. 3글자 이상의 단어가 완성되도록 놓으세요.
• 짧은 단어를 바로 가져갈까요, 긴 단어를 노릴까요? 8글자 단어는 글자 수의 6배 점수를 줍니다.
• 한 수에 단어 두 개를 만들면 콤보, 연속으로 단어를 만들면 연속 배수가 올라갑니다.
• 격자에 빈 공간을 남겨두세요. 다음 블록을 놓을 수 있는 한 게임은 계속됩니다.

특징
• 영어, 독일어, 터키어로 플레이: 언어마다 전용 사전과 글자 구성이 있습니다. 설정에서 바꿀 수 있습니다.
• 매일 새로운 데일리 퍼즐: 모두가 같은 블록을 받습니다. 스포일러 없이 결과를 공유하세요.
• 일일 미션, 주간 목표, 업적. 레벨이 오르면 테마, 타일 스타일, 보드가 열립니다.
• 단어장: 만든 모든 단어와 횟수, 처음 만든 때를 기록합니다.
• 위기의 순간을 위한 새로고침, 조커, 망치 아이템.
• 오프라인 플레이, 계정 불필요.
• 강제 광고가 없습니다.
• 색맹 팔레트, 왼손잡이 레이아웃, 동작 줄이기, 동적 글자 크기 지원.

게임 언어: 영어, 독일어, 터키어.

Harf Kombo는 무료입니다. 광고는 절대 저절로 시작되지 않으며, 선택형 보너스를 직접 고를 때만 나옵니다. 선택형 인앱 구매: Harf Kombo Premium, 아이템 팩.""",
    ),
    "id": dict(
        name="Harf Kombo: Teka-teki Kata",
        subtitle="Susun balok, ledakkan kata",
        promotionalText="Main dalam bahasa Inggris, Jerman, atau Turki! Taruh balok huruf di papan, bentuk kata mendatar dan menurun, rangkai kombo, dan selesaikan Teka-teki Harian tiap hari.",
        keywords="permainan,huruf,ejaan,kosakata,harian,offline,otak,kombo,anagram,asah otak,silang,bahasa inggris",
        description="""Taruh balok huruf di papan 8×8. Begitu sebuah kata terbentuk dari kiri ke kanan atau dari atas ke bawah, hurufnya meletus dan poin pun mengalir.

CARA BERMAIN
• Setiap balok berisi huruf. Taruh balok sehingga melengkapi kata dengan 3 huruf atau lebih.
• Ambil kata pendek sekarang, atau siapkan kata panjang? Kata 8 huruf bernilai 6 kali hurufnya.
• Dua kata dalam satu langkah adalah kombo; kata berturut-turut menaikkan pengali beruntunmu.
• Sisakan ruang kosong di papan: permainan berlangsung selama balok berikutnya masih muat.

FITUR
• Main dalam bahasa Inggris, Jerman, atau Turki: setiap bahasa punya kamus dan komposisi huruf sendiri. Ganti di Pengaturan.
• Teka-teki Harian baru setiap hari: semua orang mendapat balok yang sama, bagikan hasilmu tanpa spoiler.
• Misi harian, target mingguan, dan pencapaian; buka tema, gaya ubin, dan papan saat naik level.
• Buku Kata: setiap kata yang kamu buat, berapa kali, dan kapan pertama kali kamu membuatnya.
• Power-up Segarkan, Joker, dan Palu untuk situasi sulit.
• Bisa dimainkan offline, tanpa akun.
• Tanpa iklan paksa.
• Palet buta warna, tata letak kidal, gerakan dikurangi, dan ukuran teks dinamis.

Bahasa permainan: bahasa Inggris, Jerman, dan Turki.

Harf Kombo gratis dimainkan. Iklan tidak pernah muncul dengan sendirinya: iklan hanya diputar saat kamu memilih bonus opsional. Pembelian dalam aplikasi opsional: Harf Kombo Premium dan paket power-up.""",
    ),
    "th": dict(
        name="Harf Kombo: เกมปริศนาคำศัพท์",
        subtitle="วางบล็อก ต่อคำ ทำคอมโบ",
        promotionalText="เล่นเป็นภาษาอังกฤษ เยอรมัน หรือตุรกี! วางบล็อกตัวอักษรบนกระดาน สร้างคำแนวนอนและแนวตั้ง ต่อคอมโบ และไขปริศนาประจำวันใหม่ทุกวัน",
        keywords="เกมคำ,ตัวอักษร,สะกดคำ,รายวัน,ออฟไลน์,ฝึกสมอง,ตาราง,อักษรไขว้,ภาษาอังกฤษ,เกมฝึกสมอง,ศัพท์อังกฤษ",
        description="""วางบล็อกตัวอักษรลงบนตาราง 8×8 ทันทีที่เกิดคำจากซ้ายไปขวาหรือจากบนลงล่าง ตัวอักษรจะระเบิดและคะแนนจะไหลมา

วิธีเล่น
• ทุกบล็อกมีตัวอักษร วางให้ต่อเป็นคำที่มีตั้งแต่ 3 ตัวอักษรขึ้นไป
• จะเก็บคำสั้นตอนนี้ หรือรอสร้างคำยาว? คำ 8 ตัวอักษรได้คะแนน 6 เท่าของตัวอักษร
• สองคำในตาเดียวคือคอมโบ สร้างคำต่อเนื่องเพื่อเพิ่มตัวคูณสตรีค
• เว้นที่ว่างบนตารางไว้ เกมจะดำเนินต่อไปตราบที่บล็อกถัดไปยังวางได้

ฟีเจอร์
• เล่นเป็นภาษาอังกฤษ เยอรมัน หรือตุรกี แต่ละภาษามีพจนานุกรมและชุดตัวอักษรของตัวเอง เปลี่ยนได้ในการตั้งค่า
• ปริศนาประจำวันใหม่ทุกวัน ทุกคนได้บล็อกชุดเดียวกัน แชร์ผลลัพธ์ได้โดยไม่สปอยล์
• ภารกิจรายวัน เป้าหมายรายสัปดาห์ และความสำเร็จ ปลดล็อกธีม สไตล์ไทล์ และกระดานเมื่อเลเวลอัป
• สมุดคำศัพท์: ทุกคำที่คุณสร้าง สร้างกี่ครั้ง และสร้างครั้งแรกเมื่อไร
• พาวเวอร์อัปรีเฟรช โจ๊กเกอร์ และค้อน สำหรับช่วงคับขัน
• เล่นแบบออฟไลน์ได้ ไม่ต้องมีบัญชี
• ไม่มีโฆษณาบังคับ
• พาเลตสำหรับผู้มีภาวะตาบอดสี เลย์เอาต์สำหรับคนถนัดซ้าย ลดการเคลื่อนไหว และขนาดตัวอักษรแบบไดนามิก

ภาษาของเกม: ภาษาอังกฤษ เยอรมัน และตุรกี

Harf Kombo เล่นฟรี โฆษณาจะไม่เริ่มขึ้นเอง และจะแสดงเฉพาะเมื่อคุณเลือกโบนัสเสริมเท่านั้น การซื้อในแอปที่ไม่บังคับ: Harf Kombo Premium และแพ็กพาวเวอร์อัป""",
    ),
    "vi": dict(
        name="Harf Kombo: Trò chơi chữ",
        subtitle="Đặt khối, ghép từ, nổ điểm",
        promotionalText="Chơi bằng tiếng Anh, tiếng Đức hoặc tiếng Thổ Nhĩ Kỳ! Đặt khối chữ lên bảng, ghép từ hàng ngang và dọc, nối combo và giải Câu đố hằng ngày mới mỗi ngày.",
        keywords="ghép từ,từ vựng,chính tả,hằng ngày,ngoại tuyến,trí tuệ,combo,đảo chữ,đố vui,tiếng anh,xếp chữ",
        description="""Đặt các khối chữ cái lên lưới 8×8. Ngay khi một từ được tạo thành từ trái sang phải hoặc từ trên xuống dưới, các chữ cái sẽ nổ tung và điểm số tràn về.

CÁCH CHƠI
• Mỗi khối đều mang chữ cái. Hãy đặt khối sao cho hoàn thành một từ có từ 3 chữ cái trở lên.
• Lấy ngay từ ngắn hay chuẩn bị cho một từ dài? Một từ 8 chữ cái được điểm gấp 6 lần số chữ cái.
• Hai từ trong một nước đi là một combo; các từ liên tiếp sẽ tăng hệ số chuỗi của bạn.
• Giữ chỗ trống trên lưới: ván chơi kéo dài miễn là khối tiếp theo còn vừa chỗ.

TÍNH NĂNG
• Chơi bằng tiếng Anh, tiếng Đức hoặc tiếng Thổ Nhĩ Kỳ: mỗi ngôn ngữ có từ điển và bộ chữ cái riêng. Đổi trong Cài đặt.
• Câu đố hằng ngày mới mỗi ngày: mọi người nhận cùng các khối, chia sẻ kết quả mà không tiết lộ đáp án.
• Nhiệm vụ hằng ngày, mục tiêu hằng tuần và thành tích; mở khóa chủ đề, kiểu ô chữ và bàn chơi khi lên cấp.
• Sổ từ: mọi từ bạn đã ghép, bao nhiêu lần và lần đầu ghép khi nào.
• Vật phẩm hỗ trợ Làm mới, Joker và Búa cho những lúc khó khăn.
• Chơi ngoại tuyến, không cần tài khoản.
• Không có quảng cáo bắt buộc.
• Bảng màu cho người mù màu, bố cục cho người thuận tay trái, giảm chuyển động và cỡ chữ động.

Ngôn ngữ chơi: tiếng Anh, tiếng Đức và tiếng Thổ Nhĩ Kỳ.

Harf Kombo miễn phí. Quảng cáo không bao giờ tự bật: quảng cáo chỉ phát khi bạn chọn một phần thưởng tùy chọn. Mua hàng trong ứng dụng tùy chọn: Harf Kombo Premium và gói vật phẩm hỗ trợ.""",
    ),
    "ru": dict(
        name="Harf Kombo: Игра в слова",
        subtitle="Ставь блоки, собирай слова",
        promotionalText="Играй на английском, немецком или турецком! Ставь блоки с буквами на поле, собирай слова по горизонтали и вертикали, делай комбо и каждый день решай Головоломку дня.",
        keywords="буквы,головоломка,орфография,словарный запас,ежедневно,офлайн,мозг,комбо,анаграмма,кроссворд,логика",
        description="""Ставь блоки с буквами на поле 8×8. Как только слово складывается слева направо или сверху вниз, его буквы лопаются, а очки сыплются.

КАК ИГРАТЬ
• На каждом блоке есть буквы. Ставь его так, чтобы получилось слово из 3 букв и больше.
• Забрать короткое слово сразу или подготовить длинное? Слово из 8 букв приносит очки за буквы, умноженные на 6.
• Два слова за один ход — это комбо; слова подряд увеличивают множитель серии.
• Оставляй место на поле: игра продолжается, пока следующий блок помещается.

ВОЗМОЖНОСТИ
• Играй на английском, немецком или турецком: у каждого языка свой словарь и свой набор букв. Язык меняется в Настройках.
• Каждый день новая Головоломка дня: у всех одинаковые блоки, делись результатом без спойлеров.
• Ежедневные задания, недельная цель и достижения; открывай темы, стили плиток и игровые поля с ростом уровня.
• Книга слов: каждое собранное слово, сколько раз и когда ты собрал его впервые.
• Усилители «Обновить», «Джокер» и «Молот» для трудных моментов.
• Играй офлайн, аккаунт не нужен.
• Никакой навязанной рекламы.
• Палитра для дальтоников, режим для левшей, уменьшение движения и динамический размер текста.

Языки игры: английский, немецкий и турецкий.

Harf Kombo — бесплатная игра. Реклама никогда не запускается сама: она показывается, только когда ты выбираешь необязательный бонус. Необязательные покупки в приложении: Harf Kombo Premium и наборы усилителей.""",
    ),
    "uk": dict(
        name="Harf Kombo: Гра в слова",
        subtitle="Став блоки, збирай слова",
        promotionalText="Грай англійською, німецькою або турецькою! Став блоки з літерами на поле, складай слова по горизонталі й вертикалі, роби комбо й щодня розв'язуй нову Головоломку дня.",
        keywords="літери,головоломка,правопис,словниковий запас,щодня,офлайн,мозок,комбо,анаграма,кросворд,логіка",
        description="""Став блоки з літерами на поле 8×8. Щойно слово складається зліва направо або згори донизу, його літери лопаються, а очки сиплються.

ЯК ГРАТИ
• На кожному блоці є літери. Став його так, щоб утворилося слово з 3 або більше літер.
• Забрати коротке слово зараз чи підготувати довге? Слово з 8 літер приносить очки за літери, помножені на 6.
• Два слова за один хід — це комбо; слова поспіль збільшують множник серії.
• Залишай місце на полі: гра триває, доки наступний блок вміщається.

МОЖЛИВОСТІ
• Грай англійською, німецькою або турецькою: кожна мова має свій словник і свій набір літер. Мову можна змінити в Налаштуваннях.
• Щодня нова Головоломка дня: усі отримують однакові блоки, ділися результатом без спойлерів.
• Щоденні завдання, тижнева ціль і досягнення; відкривай теми, стилі плиток та ігрові поля з підвищенням рівня.
• Книга слів: кожне складене слово, скільки разів і коли ти склав його вперше.
• Підсилювачі «Оновити», «Джокер» і «Молот» для складних моментів.
• Грай офлайн, обліковий запис не потрібен.
• Жодної нав'язаної реклами.
• Палітра для дальтоніків, режим для шульг, зменшення руху та динамічний розмір тексту.

Мови гри: англійська, німецька та турецька.

Harf Kombo — безкоштовна гра. Реклама ніколи не вмикається сама: вона з'являється, лише коли ти обираєш необов'язковий бонус. Необов'язкові покупки в застосунку: Harf Kombo Premium та набори підсилювачів.""",
    ),
    "ar-SA": dict(
        name="Harf Kombo: لغز الكلمات",
        subtitle="ضع الكتل وفجّر الكلمات",
        promotionalText="العب بالإنجليزية أو الألمانية أو التركية! ضع كتل الحروف على اللوحة، وكوّن كلمات أفقيًا وعموديًا، وحقق الكومبو، وحُلّ لغزًا يوميًا جديدًا كل يوم.",
        keywords="حروف,ألغاز,تهجئة,مفردات,يومي,بدون إنترنت,ذكاء,كومبو,شبكة,تدريب العقل,إنجليزي,لعبة,تحدي",
        description="""ضع كتل الحروف على شبكة 8×8. في اللحظة التي تتكوّن فيها كلمة من اليسار إلى اليمين أو من الأعلى إلى الأسفل، تنفجر حروفها وتتوالى النقاط.

طريقة اللعب
• تحمل كل كتلة حروفًا. ضعها بحيث تُكمل كلمة من 3 حروف أو أكثر.
• هل تأخذ الكلمة القصيرة الآن أم تُجهّز لكلمة طويلة؟ الكلمة المكوّنة من 8 حروف تمنحك 6 أضعاف نقاط حروفها.
• كلمتان في حركة واحدة تعني كومبو، والكلمات المتتالية ترفع مُضاعِف السلسلة.
• اترك مساحة فارغة على الشبكة: تستمر اللعبة ما دامت كتلتك التالية تتسع.

المزايا
• العب بالإنجليزية أو الألمانية أو التركية: لكل لغة قاموسها الخاص وتوزيع حروفها. غيّرها من الإعدادات.
• لغز يومي جديد كل يوم: يحصل الجميع على الكتل نفسها، شارك نتيجتك دون كشف الحل.
• مهام يومية وهدف أسبوعي وإنجازات؛ افتح السمات وأنماط المربعات واللوحات كلما ارتفع مستواك.
• دفتر الكلمات: كل كلمة كوّنتها، وكم مرة، ومتى كوّنتها أول مرة.
• معززات التحديث والجوكر والمطرقة للمواقف الصعبة.
• تعمل دون اتصال بالإنترنت، ولا تحتاج إلى حساب.
• لا إعلانات إجبارية.
• لوحة ألوان لعمى الألوان، وتخطيط لمستخدمي اليد اليسرى، وتقليل الحركة، وحجم نص ديناميكي.

لغات اللعبة: الإنجليزية والألمانية والتركية.

Harf Kombo مجانية. لا يبدأ أي إعلان من تلقاء نفسه: يظهر الإعلان فقط عندما تختار مكافأة اختيارية. مشتريات اختيارية داخل التطبيق: Harf Kombo Premium وحزم المعززات.""",
    ),
}

# "What's New" for 1.2.0 (limit 4000; kept short). 1.1.0's text is in git history (8c33889).
# Mention the 1.2 P1 features (rescue offers, the word pop, the record moment...) only once they ship.
WHATS_NEW_EN = "A brand-new look: glossy buttons, gold frames and a bolder font. No more forced ads: an ad only plays when you choose a bonus. New: Harf Kombo Premium and power-up packs right inside the game."
WHATS_NEW = {
    "en-US": WHATS_NEW_EN, "en-GB": WHATS_NEW_EN, "en-CA": WHATS_NEW_EN, "en-AU": WHATS_NEW_EN,
    "tr": "Yepyeni görünüm: parlak düğmeler, altın çerçeveler ve yeni yazı tipi. Artık zorunlu reklam yok: reklam yalnızca bir bonusu sen seçtiğinde açılır. Yeni: Harf Kombo Premium ve oyunun içinden güçlendirici paketleri.",
    "de-DE": "Ganz neuer Look: glänzende Knöpfe, goldene Rahmen und eine kräftigere Schrift. Keine Zwangswerbung mehr: Werbung läuft nur, wenn du einen Bonus wählst. Neu: Harf Kombo Premium und Power-up-Pakete direkt im Spiel.",
    "fr-FR": "Un tout nouveau look : boutons brillants, cadres dorés et une police plus affirmée. Fini les pubs imposées : une pub ne s'affiche que si tu choisis un bonus. Nouveau : Harf Kombo Premium et des packs de bonus directement dans le jeu.",
    "es-ES": "Un aspecto totalmente nuevo: botones brillantes, marcos dorados y una tipografía más marcada. Se acabaron los anuncios obligatorios: solo aparece uno cuando eliges un bonus. Novedad: Harf Kombo Premium y packs de potenciadores dentro del juego.",
    "es-MX": "Un aspecto totalmente nuevo: botones brillantes, marcos dorados y una tipografía más marcada. Se acabaron los anuncios obligatorios: solo aparece uno cuando eliges un bonus. Novedad: Harf Kombo Premium y paquetes de potenciadores dentro del juego.",
    "it": "Un look tutto nuovo: pulsanti lucidi, cornici dorate e un carattere più deciso. Basta pubblicità forzata: compare solo quando scegli un bonus. Novità: Harf Kombo Premium e pacchetti di potenziamenti direttamente nel gioco.",
    "pt-BR": "Visual totalmente novo: botões brilhantes, molduras douradas e uma fonte mais marcante. Chega de anúncios obrigatórios: um anúncio só aparece quando você escolhe um bônus. Novo: Harf Kombo Premium e pacotes de power-ups direto no jogo.",
    "nl-NL": "Een gloednieuwe look: glanzende knoppen, gouden kaders en een krachtiger lettertype. Geen verplichte advertenties meer: er verschijnt er alleen een als je een bonus kiest. Nieuw: Harf Kombo Premium en power-up-pakketten direct in het spel.",
    "ja": "見た目を一新：つやのあるボタン、金色のフレーム、力強いフォント。強制広告はなくなりました。広告はボーナスを選んだときにだけ表示されます。新機能：Harf Kombo Premium と、ゲーム内ですぐ買えるパワーアップパック。",
    "ko": "완전히 새로워진 디자인: 반짝이는 버튼, 금색 테두리, 더 굵은 글꼴. 이제 강제 광고가 없습니다. 광고는 보너스를 고를 때만 나옵니다. 새 기능: Harf Kombo Premium, 그리고 게임 안에서 바로 사는 아이템 팩.",
    "id": "Tampilan baru sepenuhnya: tombol mengilap, bingkai emas, dan huruf yang lebih tegas. Tak ada lagi iklan paksa: iklan hanya diputar saat kamu memilih bonus. Baru: Harf Kombo Premium dan paket power-up langsung di dalam permainan.",
    "th": "โฉมใหม่ทั้งหมด: ปุ่มเงางาม กรอบสีทอง และฟอนต์ที่ชัดเจนขึ้น ไม่มีโฆษณาบังคับอีกต่อไป โฆษณาจะแสดงเฉพาะเมื่อคุณเลือกโบนัสเท่านั้น ใหม่: Harf Kombo Premium และแพ็กพาวเวอร์อัปที่ซื้อได้ในเกมทันที",
    "vi": "Giao diện hoàn toàn mới: nút bóng bẩy, khung viền vàng và phông chữ đậm nét hơn. Không còn quảng cáo bắt buộc: quảng cáo chỉ phát khi bạn chọn một phần thưởng. Mới: Harf Kombo Premium và gói vật phẩm hỗ trợ ngay trong trò chơi.",
    "ru": "Совершенно новый вид: глянцевые кнопки, золотые рамки и более выразительный шрифт. Больше никакой навязанной рекламы: она показывается, только когда ты выбираешь бонус. Новое: Harf Kombo Premium и наборы усилителей прямо в игре.",
    "uk": "Зовсім новий вигляд: глянцеві кнопки, золоті рамки та виразніший шрифт. Більше жодної нав'язаної реклами: вона з'являється, лише коли ти обираєш бонус. Нове: Harf Kombo Premium і набори підсилювачів просто в грі.",
    "ar-SA": "مظهر جديد كليًا: أزرار لامعة وإطارات ذهبية وخط أوضح. لا مزيد من الإعلانات الإجبارية: يظهر الإعلان فقط عندما تختار مكافأة. جديد: Harf Kombo Premium وحزم المعززات داخل اللعبة مباشرة.",
}

LIMITS = dict(name=30, subtitle=30, promotionalText=170, keywords=100, description=4000)
LANGUAGES_NOTE = {  # a line every description must contain (the word languages)
    "en": "English, German and Turkish",
    "tr": "Türkçe, İngilizce ve Almanca",
    "de": "Deutsch, Englisch und Türkisch",
    "fr": "anglais, allemand et turc",
    "es": "inglés, alemán y turco",
    "it": "inglese, tedesco e turco",
    "pt": "inglês, alemão e turco",
    "nl": "Engels, Duits en Turks",
    "ja": "英語、ドイツ語、トルコ語",
    "ko": "영어, 독일어, 터키어",
    "id": "bahasa Inggris, Jerman, dan Turki",
    "th": "ภาษาอังกฤษ เยอรมัน และตุรกี",
    "vi": "tiếng Anh, tiếng Đức và tiếng Thổ Nhĩ Kỳ",
    "ru": "английский, немецкий и турецкий",
    "uk": "англійська, німецька та турецька",
    "ar": "الإنجليزية والألمانية والتركية",
}


def check(loc, v):
    errors = []
    for k, n in LIMITS.items():
        if k not in v:
            errors.append(f"{loc}: missing {k}")
        elif len(v[k]) > n:
            errors.append(f"{loc}: {k} is {len(v[k])} > {n}")
    kw = v.get("keywords", "")
    if ", " in kw:
        errors.append(f"{loc}: keywords have spaces after commas")
    if not v.get("name", "").startswith("Harf Kombo"):
        errors.append(f"{loc}: name must start with the brand")
    return errors


def main():
    listing = {
        "_note": "App Store listing for Harf Kombo 1.2 (bundle com.owlidea.harftas, App Store Connect app "
        "6835361847). Word languages: Turkish, English, German. Generated by tool/store/translations.py; "
        "do not edit by hand. Screenshot set per locale is in 'screenshots'.",
        "locales": {},
    }
    errors = []
    for loc, v in T.items():
        errors += check(loc, v)
        shots = "tr" if loc == "tr" else "de" if loc.startswith("de") else "en"
        listing["locales"][loc] = dict(v, whatsNew=WHATS_NEW[loc], screenshots=f"docs/magaza-1.2/{shots}/iphone-6.3 (+ iphone-6.9, play-telefon)")
    for loc in T:
        lang = loc[:2]
        if LANGUAGES_NOTE[lang] not in T[loc]["description"]:
            errors.append(f"{loc}: description must name the word languages")
        if "Harf Kombo Premium" not in T[loc]["description"]:
            errors.append(f"{loc}: description must name Harf Kombo Premium (karar 34)")
    if errors:
        raise SystemExit("\n".join(errors))
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(listing, f, ensure_ascii=False, indent=1)
        f.write("\n")
    print("ok", len(listing["locales"]), "locales ->", os.path.relpath(OUT, ROOT))
    for loc, v in T.items():
        print(f"  {loc:6} name {len(v['name']):2} sub {len(v['subtitle']):2} promo {len(v['promotionalText']):3} "
              f"kw {len(v['keywords']):3} desc {len(v['description']):4}")


if __name__ == "__main__":
    main()
