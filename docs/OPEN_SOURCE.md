<div dir="rtl">

# 📖 תוכנות קוד פתוח נפוצות: הסברים ומדריכים

54 תוכנות חינמיות שהקוד שלהן פתוח לכולם. לכל אחת יש הסבר קצר, שלושה צעדים ראשונים וקישורים.

אותה רשימה נמצאת בתוך TechFlex Toolkit, בעמוד **קוד פתוח ומדריכים**, עם חיפוש והתקנה בלחיצה.

**על המדריכים:** ל-16 תוכנות יש קישור לדף בעברית, ולידו כתוב מה יש בו. לשאר לא נמצא דף טוב בעברית, ולכן הקישור הוא לתיעוד הרשמי באנגלית. "סרטונים בעברית" פותח חיפוש ב-YouTube.

## תוכן עניינים

- [יומיום](#oss-daily): Firefox, Thunderbird, VLC media player, 7-Zip, qBittorrent, Signal
- [משרד ומסמכים](#oss-office): LibreOffice, ONLYOFFICE Desktop Editors, Sumatra PDF, PDFsam Basic, NAPS2, Joplin, calibre, draw.io Desktop
- [וידאו ושמע](#oss-media): OBS Studio, Audacity, HandBrake, Kdenlive, Shotcut, Subtitle Edit
- [תמונות ועיצוב](#oss-design): GIMP, Inkscape, Krita, Blender, ShareX
- [אבטחה ופרטיות](#oss-security): KeePassXC, Bitwarden, VeraCrypt, Cryptomator, simplewall, Tor Browser
- [קבצים וגיבוי](#oss-files): Nextcloud Desktop, Syncthing, LocalSend, KopiaUI, WinDirStat, TestDisk & PhotoRec
- [מערכת ודיסק און קי](#oss-system): Rufus, Ventoy, Microsoft PowerToys, System Informer, Libre Hardware Monitor, Bulk Crap Uninstaller, VirtualBox
- [רשת ושליטה מרחוק](#oss-net): RustDesk, Wireshark, Nmap, WinSCP, WireGuard
- [פיתוח ובינה מלאכותית](#oss-dev): Git, Notepad++, VSCodium, WinMerge, Ollama

---

<a id="oss-daily"></a>
## יומיום

### Firefox

דפדפן מהיר של Mozilla, עם חסימת מעקב מובנית ותמיכה מלאה בעברית. חלופה ל-Chrome ול-Edge.

1. בהפעלה הראשונה בוחרים לייבא סימניות וסיסמאות מהדפדפן הישן.
2. בהגדרות > פרטיות ואבטחה בוחרים את רמת הגנת המעקב.
3. מתקינים את התוסף uBlock Origin מתוך addons.mozilla.org כדי לחסום פרסומות.

[האתר הרשמי](https://www.firefox.com/) · [מדריך רשמי (אנגלית)](https://support.mozilla.org/en-US/products/firefox) · [דף בעברית](https://support.mozilla.org/he/products/firefox/installation-and-updates) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Firefox%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

על הדף בעברית: מרכז העזרה של Mozilla. חלק מהדפים עדיין באנגלית.

התקנה: `winget install -e --id Mozilla.Firefox` · רישיון: MPL-2.0

### Thunderbird

תוכנת דואר, יומן ואנשי קשר לכמה חשבונות יחד, כמו Gmail ו-Yahoo. חלופה ל-Outlook.

1. פותחים את התוכנה ומקלידים שם, כתובת מייל וסיסמה.
2. הגדרות השרת נמצאות לבד. ב-Gmail נפתח חלון התחברות של Google.
3. בוחרים IMAP כדי שהמיילים יישארו גם בשרת.

[האתר הרשמי](https://www.thunderbird.net/) · [מדריך רשמי (אנגלית)](https://support.mozilla.org/en-US/products/thunderbird) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Thunderbird%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id Mozilla.Thunderbird` · רישיון: MPL-2.0

### VLC media player

נגן שפותח כמעט כל קובץ וידאו ושמע בלי להתקין קודקים, כולל כתוביות בעברית.

1. גוררים קובץ לחלון של VLC, והוא מתנגן.
2. קובץ כתוביות עם אותו שם באותה תיקייה נטען לבד.
3. אם העברית משובשת: כלים > העדפות > כתוביות, ובוחרים קידוד Windows-1255.

[האתר הרשמי](https://www.videolan.org/vlc/) · [מדריך רשמי (אנגלית)](https://docs.videolan.me/vlc-user/desktop/3.0/en/index.html) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20VLC%20media%20player%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id VideoLAN.VLC` · רישיון: GPL-2.0

### 7-Zip

פותח ויוצר קובצי ZIP ו-7z, ופותח גם RAR. חלופה ל-WinRAR.

1. לחצן ימני על קובץ דחוס > 7-Zip > Extract כדי לחלץ.
2. לחצן ימני על תיקייה > 7-Zip > Add to archive כדי לדחוס.
3. כדי להגן בסיסמה: בוחרים 7z, מקלידים סיסמה ומסמנים Encrypt file names.

[האתר הרשמי](https://www.7-zip.org/) · [מדריך רשמי (אנגלית)](https://www.7-zip.org/faq.html) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%207-Zip%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id 7zip.7zip` · רישיון: LGPL-2.1

### qBittorrent

תוכנת טורנט נקייה בלי פרסומות. מתאימה להורדת קובצי ISO של Linux וקבצים חופשיים גדולים.

1. פותחים קובץ torrent או מדביקים קישור magnet.
2. בוחרים תיקייה ומסמנים רק את הקבצים שצריך.
3. בכלים > אפשרויות > מהירות מגבילים העלאה והורדה. מורידים רק תוכן שמותר להוריד.

[האתר הרשמי](https://www.qbittorrent.org/) · [מדריך רשמי (אנגלית)](https://github.com/qbittorrent/qBittorrent/wiki) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20qBittorrent%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id qBittorrent.qBittorrent` · רישיון: GPL-2.0

### Signal

הודעות ושיחות מוצפנות מקצה לקצה. הגרסה למחשב מתחברת לחשבון שבטלפון.

1. מתקינים קודם את Signal בטלפון ונרשמים.
2. במחשב מופיע קוד QR.
3. בטלפון: הגדרות > מכשירים מקושרים, וסורקים את הקוד.

[האתר הרשמי](https://signal.org/) · [מדריך רשמי (אנגלית)](https://support.signal.org/hc/en-us) · [דף בעברית](https://www.privacyguides.org/he/real-time-communication/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Signal%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

על הדף בעברית: דף הסבר והשוואה, לא מדריך שלב אחר שלב.

התקנה: `winget install -e --id OpenWhisperSystems.Signal` · רישיון: AGPL-3.0

---

<a id="oss-office"></a>
## משרד ומסמכים

### LibreOffice

חבילת משרד מלאה: מסמכים, גיליונות ומצגות. פותחת ושומרת קובצי Word, Excel ו-PowerPoint.

1. פותחים את Writer למסמך, Calc לגיליון או Impress למצגת.
2. לכתיבה מימין לשמאל לוחצים על Ctrl ו-Shift הימניים.
3. כדי לשלוח למי שיש לו Office: קובץ > שמירה בשם, ובוחרים docx או xlsx.

[האתר הרשמי](https://www.libreoffice.org/) · [מדריך רשמי (אנגלית)](https://books.libreoffice.org/en/) · [דף בעברית](https://he.wikibooks.org/wiki/%D7%90%D7%95%D7%A4%D7%9F_%D7%90%D7%95%D7%A4%D7%99%D7%A1) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20LibreOffice%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

על הדף בעברית: ספר על OpenOffice, שממנה התפתחה LibreOffice. רוב העקרונות זהים.

התקנה: `winget install -e --id TheDocumentFoundation.LibreOffice` · רישיון: MPL-2.0

### ONLYOFFICE Desktop Editors

חבילת משרד במראה שמזכיר את Microsoft Office, עם תאימות טובה לקובצי docx ו-xlsx.

1. במסך הפתיחה בוחרים מסמך, גיליון או מצגת.
2. קבצים קיימים נפתחים בלחיצה כפולה או בגרירה.
3. את שפת הממשק משנים ב-Settings > Interface language.

[האתר הרשמי](https://www.onlyoffice.com/desktop.aspx) · [מדריך רשמי (אנגלית)](https://helpcenter.onlyoffice.com/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20ONLYOFFICE%20Desktop%20Editors%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id ONLYOFFICE.DesktopEditors` · רישיון: AGPL-3.0

### Sumatra PDF

קורא PDF קטן ומהיר מאוד, שפותח גם ספרי ePub. טוב למחשבים חלשים.

1. פותחים קובץ PDF. התוכנה זוכרת באיזה עמוד עצרתם.
2. Ctrl+F לחיפוש, F11 למסך מלא.
3. כדי שכל קובצי ה-PDF ייפתחו בה: הגדרות Windows > אפליקציות ברירת מחדל.

[האתר הרשמי](https://www.sumatrapdfreader.org/) · [מדריך רשמי (אנגלית)](https://www.sumatrapdfreader.org/manual) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Sumatra%20PDF%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id SumatraPDF.SumatraPDF` · רישיון: GPL-3.0

### PDFsam Basic

מיזוג, פיצול וסיבוב של קובצי PDF על המחשב, בלי להעלות אותם לאתר זר.

1. בוחרים Merge למיזוג או Split לפיצול.
2. גוררים את הקבצים לרשימה ומסדרים את הסדר.
3. בוחרים שם לקובץ החדש ולוחצים Run.

[האתר הרשמי](https://pdfsam.org/pdfsam-basic/) · [מדריך רשמי (אנגלית)](https://pdfsam.org/pdfsam-basic/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20PDFsam%20Basic%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id PDFsam.PDFsam` · רישיון: AGPL-3.0

### NAPS2

סריקה מהירה מסורק ל-PDF, עם זיהוי טקסט (OCR) גם בעברית.

1. יוצרים פרופיל ובוחרים את הסורק (WIA או TWAIN).
2. לוחצים Scan ומסדרים את הדפים בגרירה.
3. לוחצים OCR, מורידים את השפה Hebrew ושומרים כ-PDF.

[האתר הרשמי](https://www.naps2.com/) · [מדריך רשמי (אנגלית)](https://www.naps2.com/support) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20NAPS2%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id Cyanfish.NAPS2` · רישיון: GPL-2.0

### Joplin

פתקים ורשימות משימות עם סנכרון מוצפן בין מחשב לטלפון. חלופה ל-Evernote ול-OneNote.

1. יוצרים מחברת ובתוכה פתק חדש.
2. ב-Tools > Options > Synchronisation בוחרים לאן לסנכרן, למשל Dropbox או OneDrive.
3. ב-Encryption מפעילים הצפנה ושומרים את הסיסמה במקום בטוח.

[האתר הרשמי](https://joplinapp.org/) · [מדריך רשמי (אנגלית)](https://joplinapp.org/help/) · [דף בעברית](https://www.privacyguides.org/he/notebooks/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Joplin%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

על הדף בעברית: דף הסבר והשוואה, לא מדריך שלב אחר שלב.

התקנה: `winget install -e --id Joplin.Joplin` · רישיון: AGPL-3.0

### calibre

ספרייה לספרים דיגיטליים: סידור, קריאה, המרה בין פורמטים ושליחה ל-Kindle.

1. בהפעלה הראשונה בוחרים תיקייה לספרייה ואת סוג הקורא.
2. גוררים ספרים לחלון.
3. לחצן ימני > המרת ספרים כדי לשנות פורמט, למשל ל-EPUB.

[האתר הרשמי](https://calibre-ebook.com/) · [מדריך רשמי (אנגלית)](https://manual.calibre-ebook.com/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20calibre%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id calibre.calibre` · רישיון: GPL-3.0

### draw.io Desktop

תרשימי זרימה, מבנה ארגוני ודיאגרמות רשת, בלי חשבון ובלי ענן. חלופה ל-Visio.

1. בוחרים Create New Diagram ותבנית.
2. גוררים צורות מהצד ומחברים ביניהן בחיצים.
3. כדי לשתף: File > Export as, ובוחרים PNG או PDF.

[האתר הרשמי](https://www.drawio.com/) · [מדריך רשמי (אנגלית)](https://www.drawio.com/docs/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20draw.io%20Desktop%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id JGraph.Draw` · רישיון: Apache-2.0

---

<a id="oss-media"></a>
## וידאו ושמע

### OBS Studio

הקלטת מסך ושידור חי ל-YouTube ול-Twitch, בלי הגבלת זמן ובלי סימן מים.

1. באשף הפתיחה בוחרים אם המטרה היא הקלטה או שידור.
2. תחת Sources לוחצים + ובוחרים Display Capture להקלטת כל המסך.
3. לוחצים Start Recording. הקובץ נשמר בתיקיית הסרטונים.

[האתר הרשמי](https://obsproject.com/) · [מדריך רשמי (אנגלית)](https://obsproject.com/kb/quick-start-guide) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20OBS%20Studio%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id OBSProject.OBSStudio` · רישיון: GPL-2.0

### Audacity

הקלטה ועריכת שמע: חיתוך, ניקוי רעש והכנת פודקאסט.

1. בוחרים מיקרופון ולוחצים על כפתור ההקלטה האדום.
2. מסמנים קטע בעכבר ולוחצים Delete כדי למחוק.
3. כדי לשמור MP3 או WAV: File > Export Audio.

[האתר הרשמי](https://www.audacityteam.org/) · [מדריך רשמי (אנגלית)](https://support.audacityteam.org/) · [דף בעברית](https://meyda.education.gov.il/files/edu-hub/sherut/M_Audacity.pdf) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Audacity%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

על הדף בעברית: מדריך PDF של משרד החינוך.

התקנה: `winget install -e --id Audacity.Audacity` · רישיון: GPL-3.0

### HandBrake

המרת סרטונים והקטנת הנפח שלהם, למשל לפני שליחה במייל או העלאה.

1. גוררים סרטון לחלון.
2. בוחרים Preset. ברוב המקרים מתאים Fast 1080p30.
3. בוחרים איפה לשמור ולוחצים Start Encode.

[האתר הרשמי](https://handbrake.fr/) · [מדריך רשמי (אנגלית)](https://handbrake.fr/docs/en/latest/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20HandBrake%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id HandBrake.HandBrake` · רישיון: GPL-2.0

### Kdenlive

עורך וידאו עם כמה ערוצים, מעברים, אפקטים וכתוביות. חלופה ל-Premiere לפרויקטים רגילים.

1. גוררים סרטונים ל-Project Bin ומשם לציר הזמן.
2. לוחצים X לכלי החיתוך ו-S לחזרה לכלי הבחירה.
3. כדי לייצא: Project > Render, ובוחרים MP4.

[האתר הרשמי](https://kdenlive.org/) · [מדריך רשמי (אנגלית)](https://docs.kdenlive.org/en/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Kdenlive%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id KDE.Kdenlive` · רישיון: GPL-3.0

### Shotcut

עורך וידאו פשוט יותר מ-Kdenlive. טוב לחיתוך מהיר ולחיבור סרטונים.

1. פותחים סרטון וגוררים אותו ל-Timeline.
2. עומדים על נקודה ולוחצים S כדי לפצל.
3. כדי לשמור: File > Export > Video.

[האתר הרשמי](https://www.shotcut.org/) · [מדריך רשמי (אנגלית)](https://www.shotcut.org/tutorials/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Shotcut%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id Meltytech.Shotcut` · רישיון: GPL-3.0

### Subtitle Edit

יצירה, תיקון ותזמון של כתוביות, כולל תיקון כיווניות בעברית.

1. פותחים קובץ כתוביות וגוררים אליו את הסרטון.
2. אם הכתוביות מאחרות: Synchronization > Adjust all times.
3. אם סימני הפיסוק בצד הלא נכון, משתמשים בפקודות ה-RTL בתפריט Edit.

[האתר הרשמי](https://www.nikse.dk/subtitleedit) · [מדריך רשמי (אנגלית)](https://www.nikse.dk/subtitleedit/help) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Subtitle%20Edit%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id Nikse.SubtitleEdit` · רישיון: GPL-3.0

---

<a id="oss-design"></a>
## תמונות ועיצוב

### GIMP

עריכת תמונות מתקדמת עם שכבות ומסכות. חלופה ל-Photoshop.

1. פותחים תמונה ב-File > Open.
2. עובדים בשכבות (Layer > New Layer) כדי לא לפגוע במקור.
3. כדי לשמור JPG או PNG: File > Export As. שמירה רגילה יוצרת קובץ XCF לעריכה.

[האתר הרשמי](https://www.gimp.org/) · [מדריך רשמי (אנגלית)](https://www.gimp.org/tutorials/) · [דף בעברית](https://he.wikibooks.org/wiki/GIMP) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20GIMP%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

על הדף בעברית: ספר חופשי בוויקיספר. נכתב לגרסה ישנה יותר.

התקנה: `winget install -e --id GIMP.GIMP.3` · רישיון: GPL-3.0

### Inkscape

גרפיקה וקטורית: לוגואים, אייקונים ושלטים שלא מאבדים איכות בהגדלה. חלופה ל-Illustrator.

1. מציירים צורה עם הכלים שבצד.
2. הפקודה Path > Trace Bitmap הופכת תמונה פשוטה לווקטור.
3. שומרים כ-SVG לעריכה, ומייצאים PNG ב-File > Export.

[האתר הרשמי](https://inkscape.org/) · [מדריך רשמי (אנגלית)](https://inkscape.org/learn/tutorials/) · [דף בעברית](https://he.wikibooks.org/wiki/Inkscape) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Inkscape%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

על הדף בעברית: ספר חופשי בוויקיספר. נכתב לגרסה ישנה יותר.

התקנה: `winget install -e --id Inkscape.Inkscape` · רישיון: GPL-3.0

### Krita

ציור דיגיטלי ואיור עם מברשות רבות ותמיכה בעט ובלוח גרפי.

1. לוחצים File > New ובוחרים גודל דף.
2. בוחרים מברשת מהחלונית Brush Presets.
3. מוסיפים שכבה נפרדת לסקיצה ושכבה לצבע.

[האתר הרשמי](https://krita.org/) · [מדריך רשמי (אנגלית)](https://docs.krita.org/en/user_manual/getting_started.html) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Krita%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id KDE.Krita` · רישיון: GPL-3.0

### Blender

מידול תלת-ממד, אנימציה ורינדור ברמה מקצועית.

1. מסובבים את המבט בלחיצה על גלגלת העכבר.
2. המקש G מזיז, R מסובב ו-S משנה גודל לאובייקט המסומן.
3. המקש F12 יוצר תמונה סופית.

[האתר הרשמי](https://www.blender.org/) · [מדריך רשמי (אנגלית)](https://docs.blender.org/manual/en/latest/) · [דף בעברית](https://he.wikibooks.org/wiki/Blender_3D_%D7%9E%D7%9E%D7%AA%D7%97%D7%99%D7%9C_%D7%9C%D7%9E%D7%AA%D7%A7%D7%93%D7%9D) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Blender%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

על הדף בעברית: ספר חופשי בוויקיספר. נכתב לגרסה ישנה יותר.

התקנה: `winget install -e --id BlenderFoundation.Blender` · רישיון: GPL-3.0

### ShareX

צילום מסך, הקלטה ל-GIF, סימון חצים וטשטוש. שימושי להכנת הסברים ללקוחות.

1. הקיצור Ctrl+PrintScreen מצלם אזור מהמסך.
2. בעורך מוסיפים חצים וטקסט, ומטשטשים פרטים אישיים.
3. בודקים ב-After capture tasks שההעלאה לאינטרנט כבויה אם לא צריך אותה.

[האתר הרשמי](https://getsharex.com/) · [מדריך רשמי (אנגלית)](https://getsharex.com/docs/region-capture) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20ShareX%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id ShareX.ShareX` · רישיון: GPL-3.0

---

<a id="oss-security"></a>
## אבטחה ופרטיות

### KeePassXC

מנהל סיסמאות ששומר הכול בקובץ מוצפן אצלכם במחשב, בלי ענן ובלי חשבון.

1. יוצרים מסד נתונים חדש ובוחרים סיסמת-על ארוכה.
2. מוסיפים רשומה לכל אתר ולוחצים על הקובייה כדי ליצור סיסמה חזקה.
3. מגבים את קובץ ה-kdbx למקום נוסף. בלי סיסמת-העל אי אפשר לשחזר אותו.

[האתר הרשמי](https://keepassxc.org/) · [מדריך רשמי (אנגלית)](https://keepassxc.org/docs/KeePassXC_GettingStarted) · [דף בעברית](https://www.privacyguides.org/he/passwords/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20KeePassXC%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

על הדף בעברית: דף הסבר והשוואה, לא מדריך שלב אחר שלב.

התקנה: `winget install -e --id KeePassXCTeam.KeePassXC` · רישיון: GPL-3.0

### Bitwarden

מנהל סיסמאות שמסתנכרן בין המחשב, הטלפון והדפדפן. הגרסה החינמית מספיקה לרוב האנשים.

1. פותחים חשבון עם סיסמת-על ארוכה.
2. מפעילים אימות דו-שלבי בהגדרות החשבון.
3. מתקינים את תוסף הדפדפן ומייבאים סיסמאות מ-Chrome.

[האתר הרשמי](https://bitwarden.com/) · [מדריך רשמי (אנגלית)](https://bitwarden.com/help/) · [דף בעברית](https://www.privacyguides.org/he/passwords/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Bitwarden%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

על הדף בעברית: דף הסבר והשוואה, לא מדריך שלב אחר שלב.

התקנה: `winget install -e --id Bitwarden.Bitwarden` · רישיון: GPL-3.0

### VeraCrypt

הצפנה של דיסק און קי שלם או כספת מוצפנת בתוך קובץ. שימושי במיוחד ב-Windows Home.

1. כדי ליצור כספת בקובץ: Create Volume > file container.
2. בוחרים אות כונן, לוחצים Mount ומקלידים סיסמה.
3. בסיום מנתקים את הכונן. הצפנת כונן קיים עלולה למחוק אותו, לכן מגבים קודם.

[האתר הרשמי](https://veracrypt.io/) · [מדריך רשמי (אנגלית)](https://veracrypt.io/en/Beginner%27s%20Tutorial.html) · [דף בעברית](https://www.privacyguides.org/he/encryption/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20VeraCrypt%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

על הדף בעברית: דף הסבר והשוואה, לא מדריך שלב אחר שלב.

התקנה: `winget install -e --id IDRIX.VeraCrypt` · רישיון: Apache-2.0 / TrueCrypt 3.0

### Cryptomator

מצפין קבצים לפני שהם עולים ל-Google Drive, OneDrive או Dropbox.

1. יוצרים כספת חדשה בתוך תיקיית הענן.
2. בוחרים סיסמה ושומרים את מפתח השחזור.
3. פותחים את הכספת (Unlock) ועובדים בכונן הווירטואלי שמופיע.

[האתר הרשמי](https://cryptomator.org/) · [מדריך רשמי (אנגלית)](https://docs.cryptomator.org/) · [דף בעברית](https://www.privacyguides.org/he/encryption/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Cryptomator%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

על הדף בעברית: דף הסבר והשוואה, לא מדריך שלב אחר שלב.

התקנה: `winget install -e --id Cryptomator.Cryptomator` · רישיון: GPL-3.0

### simplewall

מראה איזו תוכנה מנסה לצאת לאינטרנט ומאפשר לחסום אותה.

1. לוחצים Enable filters.
2. כשמופיעה הודעה על תוכנה, בוחרים Allow או Block.
3. אם האינטרנט נעלם, לוחצים Disable filters ובודקים מה נחסם.

[האתר הרשמי](https://github.com/henrypp/simplewall) · [מדריך רשמי (אנגלית)](https://github.com/henrypp/simplewall#readme) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20simplewall%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id Henry++.simplewall` · רישיון: GPL-3.0

### Tor Browser

גלישה דרך רשת Tor שמסתירה את כתובת ה-IP. איטי יותר מדפדפן רגיל.

1. פותחים ולוחצים Connect.
2. לא מתחברים לחשבונות אישיים, כי זה מבטל את האנונימיות.
3. לא מתקינים תוספים, כדי לא לבלוט.

[האתר הרשמי](https://www.torproject.org/) · [מדריך רשמי (אנגלית)](https://support.torproject.org/) · [דף בעברית](https://www.privacyguides.org/he/tor/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Tor%20Browser%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

על הדף בעברית: דף הסבר והשוואה, לא מדריך שלב אחר שלב.

התקנה: `winget install -e --id TorProject.TorBrowser` · רישיון: BSD-3-Clause / MPL-2.0

---

<a id="oss-files"></a>
## קבצים וגיבוי

### Nextcloud Desktop

סנכרון תיקיות עם שרת ענן פרטי. חלופה ל-Google Drive למי שיש לו שרת או ספק Nextcloud.

1. צריך קודם כתובת של שרת Nextcloud וחשבון בו.
2. מקלידים את הכתובת ומאשרים את ההתחברות בדפדפן.
3. בוחרים אילו תיקיות לסנכרן.

[האתר הרשמי](https://nextcloud.com/) · [מדריך רשמי (אנגלית)](https://docs.nextcloud.com/server/latest/user_manual/en/desktop/index.html) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Nextcloud%20Desktop%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id Nextcloud.NextcloudDesktop` · רישיון: GPL-2.0

### Syncthing

סנכרון תיקיות ישירות בין מכשירים, בלי ענן באמצע.

1. מתקינים בשני המכשירים ופותחים בדפדפן את 127.0.0.1:8384.
2. מוסיפים את מזהה המכשיר השני ומאשרים בשני הצדדים.
3. משתפים תיקייה. מה שנמחק בצד אחד נמחק גם בשני, ולכן זה לא תחליף לגיבוי.

[האתר הרשמי](https://syncthing.net/) · [מדריך רשמי (אנגלית)](https://docs.syncthing.net/intro/getting-started.html) · [דף בעברית](https://www.privacyguides.org/he/file-sharing/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Syncthing%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

על הדף בעברית: דף הסבר והשוואה, לא מדריך שלב אחר שלב.

התקנה: `winget install -e --id Syncthing.Syncthing` · רישיון: MPL-2.0

### LocalSend

שליחת קבצים בין טלפון למחשב באותה רשת Wi-Fi, כמו AirDrop, לכל המערכות.

1. מתקינים בשני המכשירים ומתחברים לאותה רשת.
2. בוחרים Send, קובץ ומכשיר יעד.
3. מאשרים בצד המקבל. אם לא רואים את המכשיר, בודקים את חומת האש.

[האתר הרשמי](https://localsend.org/) · [מדריך רשמי (אנגלית)](https://github.com/localsend/localsend#readme) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20LocalSend%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id LocalSend.LocalSend` · רישיון: Apache-2.0

### KopiaUI

גיבוי מוצפן ואוטומטי של תיקיות לכונן חיצוני, לשרת או לענן.

1. בוחרים יעד לגיבוי ומגדירים סיסמה. בלעדיה אין שחזור.
2. לוחצים New Snapshot, בוחרים תיקייה ומגדירים תזמון.
3. בודקים שחזור של קובץ אחד לפני שסומכים על הגיבוי.

[האתר הרשמי](https://kopia.io/) · [מדריך רשמי (אנגלית)](https://kopia.io/docs/getting-started/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20KopiaUI%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id Kopia.KopiaUI` · רישיון: Apache-2.0

### WinDirStat

מפה צבעונית שמראה מה תופס מקום בדיסק.

1. בוחרים כונן ומחכים לסיום הסריקה.
2. לוחצים על המלבנים הגדולים כדי לראות איזה קובץ זה.
3. מוחקים רק קבצים שמכירים. לא נוגעים בתיקיית Windows.

[האתר הרשמי](https://windirstat.net/) · [מדריך רשמי (אנגלית)](https://github.com/windirstat/windirstat#readme) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20WinDirStat%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id WinDirStat.WinDirStat` · רישיון: GPL-2.0

### TestDisk & PhotoRec

שחזור מחיצות שנמחקו (TestDisk) וקבצים ותמונות שנמחקו (PhotoRec).

1. מפסיקים מיד לכתוב לדיסק שממנו משחזרים.
2. מריצים את qphotorec ובוחרים את הדיסק ואת סוגי הקבצים.
3. שומרים את הקבצים המשוחזרים בכונן אחר, אף פעם לא באותו דיסק.

[האתר הרשמי](https://www.cgsecurity.org/) · [מדריך רשמי (אנגלית)](https://www.cgsecurity.org/testdisk_doc/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20TestDisk%20%26%20PhotoRec%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id CGSecurity.TestDisk` · רישיון: GPL-2.0

---

<a id="oss-system"></a>
## מערכת ודיסק און קי

### Rufus

הכנת דיסק און קי להתקנת Windows או Linux מתוך קובץ ISO.

1. מחברים דיסק און קי שאפשר למחוק ובוחרים אותו ב-Device.
2. לוחצים SELECT ובוחרים קובץ ISO.
3. למחשב חדש משאירים GPT ו-UEFI ולוחצים START. כל מה שעל הכונן נמחק.

[האתר הרשמי](https://rufus.ie/) · [מדריך רשמי (אנגלית)](https://github.com/pbatard/rufus/wiki/FAQ) · [דף בעברית](https://mytechdesk.co.il/24h2-on-unsupported-hardware/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Rufus%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

על הדף בעברית: מדריך לשדרוג מחשב ישן ל-Windows 11 בעזרת Rufus.

התקנה: `winget install -e --id Rufus.Rufus` · רישיון: GPL-3.0

### Ventoy

דיסק און קי אחד עם הרבה קובצי ISO, ובחירה ביניהם בזמן העלייה.

1. מריצים Ventoy2Disk, בוחרים כונן ולוחצים Install. הכונן נמחק.
2. מעתיקים אליו קובצי ISO כמו לכל כונן רגיל.
3. מאתחלים מהכונן ובוחרים ISO מהתפריט.

[האתר הרשמי](https://www.ventoy.net/) · [מדריך רשמי (אנגלית)](https://www.ventoy.net/en/doc_start.html) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Ventoy%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id Ventoy.Ventoy` · רישיון: GPL-3.0

### Microsoft PowerToys

אוסף כלים מ-Microsoft: סידור חלונות, שינוי שם לקבצים רבים, העתקת טקסט מתמונה ועוד.

1. פותחים את ההגדרות ומפעילים רק את הכלים שצריך.
2. הקיצור Win+Shift+` פותח את עורך האזורים של FancyZones.
3. הקיצור Win+Shift+T מעתיק טקסט מכל אזור במסך.

[האתר הרשמי](https://github.com/microsoft/PowerToys) · [מדריך רשמי (אנגלית)](https://learn.microsoft.com/en-us/windows/powertoys/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Microsoft%20PowerToys%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id Microsoft.PowerToys` · רישיון: MIT

### System Informer

מנהל משימות מתקדם שמראה כל תהליך, חיבור רשת וקובץ פתוח.

1. עומדים עם העכבר על תהליך כדי לראות מאיפה הוא רץ.
2. הקיצור Ctrl+F מוצא איזו תוכנה נועלת קובץ.
3. לא סוגרים תהליכים של Windows שלא מכירים.

[האתר הרשמי](https://systeminformer.com/) · [מדריך רשמי (אנגלית)](https://github.com/winsiderss/systeminformer#readme) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20System%20Informer%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id WinsiderSS.SystemInformer` · רישיון: MIT

### Libre Hardware Monitor

טמפרטורות, מהירות מאווררים, מתחים ועומס של המעבד והכרטיס הגרפי.

1. מריצים כמנהל כדי לראות את כל החיישנים.
2. העמודה Max מראה את הערך הגבוה ביותר מאז ההפעלה.
3. מפעילים עומס כמה דקות ובודקים אם הטמפרטורה ממשיכה לעלות.

[האתר הרשמי](https://github.com/LibreHardwareMonitor/LibreHardwareMonitor) · [מדריך רשמי (אנגלית)](https://github.com/LibreHardwareMonitor/LibreHardwareMonitor#readme) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Libre%20Hardware%20Monitor%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id LibreHardwareMonitor.LibreHardwareMonitor` · רישיון: MPL-2.0

### Bulk Crap Uninstaller

הסרת הרבה תוכנות בבת אחת, כולל שאריות.

1. מסמנים את התוכנות להסרה.
2. מאשרים יצירת נקודת שחזור לפני שמתחילים.
3. עוברים על רשימת השאריות ומוחקים רק מה שמסומן בביטחון גבוה.

[האתר הרשמי](https://www.bcuninstaller.com/) · [מדריך רשמי (אנגלית)](https://github.com/BCUninstaller/Bulk-Crap-Uninstaller#readme) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Bulk%20Crap%20Uninstaller%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id Klocman.BulkCrapUninstaller` · רישיון: Apache-2.0

### VirtualBox

מחשב וירטואלי בתוך המחשב, לבדיקת מערכות הפעלה ותוכנות בלי סיכון.

1. בודקים שהווירטואליזציה (VT-x או SVM) מופעלת ב-BIOS.
2. לוחצים New, בוחרים ISO ומקצים לפחות 4GB זיכרון.
3. יוצרים Snapshot לפני ניסוי. חבילת Extension Pack היא ברישיון נפרד, לא חינמי לעסקים.

[האתר הרשמי](https://www.virtualbox.org/) · [מדריך רשמי (אנגלית)](https://www.virtualbox.org/manual/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20VirtualBox%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id Oracle.VirtualBox` · רישיון: GPL-3.0

---

<a id="oss-net"></a>
## רשת ושליטה מרחוק

### RustDesk

שליטה מרחוק במחשב, עם אפשרות לשרת משלכם. חלופה ל-TeamViewer ול-AnyDesk.

1. פותחים בשני המחשבים.
2. מקלידים את המזהה של המחשב המרוחק ולוחצים Connect.
3. מאשרים בצד השני או מקלידים סיסמה. לא נותנים מזהה וסיסמה למי שמתקשר ומבקש.

[האתר הרשמי](https://rustdesk.com/) · [מדריך רשמי (אנגלית)](https://rustdesk.com/docs/en/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20RustDesk%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

הורדה: [RustDesk](https://github.com/rustdesk/rustdesk/releases/latest) (לא נמצאת ב-winget) · רישיון: AGPL-3.0

### Wireshark

לכידה וניתוח של תעבורת רשת, לאיתור תקלות.

1. לחיצה כפולה על כרטיס הרשת מתחילה לכידה.
2. מסננים בשורה העליונה, למשל dns או ip.addr == 192.168.1.1.
3. לוכדים רק ברשת שלכם או באישור הבעלים שלה.

[האתר הרשמי](https://www.wireshark.org/) · [מדריך רשמי (אנגלית)](https://www.wireshark.org/docs/wsug_html_chunked/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Wireshark%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id WiresharkFoundation.Wireshark` · רישיון: GPL-2.0

### Nmap

סורק אילו מכשירים ופורטים פתוחים ברשת, עם ממשק גרפי בשם Zenmap. הקוד גלוי, ברישיון NPSL משלו.

1. הפקודה nmap -sn 192.168.1.0/24 מראה אילו מכשירים מחוברים.
2. הפקודה nmap 192.168.1.10 מראה פורטים פתוחים במכשיר אחד.
3. סורקים רק רשתות שלכם או באישור בכתב.

[האתר הרשמי](https://nmap.org/) · [מדריך רשמי (אנגלית)](https://nmap.org/book/man.html) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Nmap%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id Insecure.Nmap` · רישיון: NPSL

### WinSCP

העברת קבצים לשרתים ב-SFTP, SCP ו-FTP בחלון של שני צדדים.

1. בוחרים SFTP ומקלידים כתובת, משתמש וסיסמה או מפתח.
2. בחיבור ראשון בודקים את טביעת האצבע של השרת.
3. גוררים קבצים בין הצד המקומי לשרת.

[האתר הרשמי](https://winscp.net/) · [מדריך רשמי (אנגלית)](https://winscp.net/eng/docs/guides) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20WinSCP%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id WinSCP.WinSCP` · רישיון: GPL-3.0

### WireGuard

חיבור VPN מהיר ופשוט, למשל מהבית לרשת של המשרד.

1. מקבלים קובץ conf ממנהל הרשת או מהנתב.
2. לוחצים Import tunnel(s) from file.
3. לוחצים Activate. לא משתפים את הקובץ, כי יש בו מפתח פרטי.

[האתר הרשמי](https://www.wireguard.com/) · [מדריך רשמי (אנגלית)](https://www.wireguard.com/quickstart/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20WireGuard%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id WireGuard.WireGuard` · רישיון: MIT / GPL-2.0

---

<a id="oss-dev"></a>
## פיתוח ובינה מלאכותית

### Git

ניהול גרסאות לקוד: היסטוריה, ענפים ועבודה בצוות.

1. מגדירים שם ומייל עם הפקודות git config --global user.name ו-git config --global user.email.
2. מורידים פרויקט עם git clone והכתובת שלו.
3. שומרים שינוי עם git add . ואחריו git commit -m "message".

[האתר הרשמי](https://git-scm.com/) · [מדריך רשמי (אנגלית)](https://git-scm.com/book/en/v2) · [דף בעברית](https://coddy.tech/cheat-sheets/he/git) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Git%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

על הדף בעברית: דף עזר עם הפקודות הנפוצות.

התקנה: `winget install -e --id Git.Git` · רישיון: GPL-2.0

### Notepad++

עורך טקסט וקוד קל ומהיר. טוב לקובצי לוג, הגדרות וסקריפטים.

1. מחפשים עם Ctrl+F, ובלשונית Find in Files מחפשים בכל התיקייה.
2. אם העברית משובשת: Encoding > Character sets > Hebrew.
3. הקיצור Ctrl+Alt+R מעביר לכתיבה מימין לשמאל.

[האתר הרשמי](https://notepad-plus-plus.org/) · [מדריך רשמי (אנגלית)](https://npp-user-manual.org/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Notepad%2B%2B%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id Notepad++.Notepad++` · רישיון: GPL-3.0

### VSCodium

העורך של VS Code בלי איסוף הנתונים של Microsoft.

1. פותחים תיקיית פרויקט ב-File > Open Folder.
2. הקיצור Ctrl+Shift+P פותח את כל הפקודות.
3. ההרחבות מגיעות מ-Open VSX, ולכן חלק מהרחבות Microsoft חסרות.

[האתר הרשמי](https://vscodium.com/) · [מדריך רשמי (אנגלית)](https://code.visualstudio.com/docs) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20VSCodium%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id VSCodium.VSCodium` · רישיון: MIT

### WinMerge

השוואה בין שני קבצים או תיקיות, ומיזוג ההבדלים.

1. מסמנים שני קבצים, לחצן ימני > WinMerge.
2. ההבדלים מסומנים בצבע.
3. הקיצור Alt עם חץ ימינה או שמאלה מעתיק הבדל לצד השני. שומרים ב-Ctrl+S.

[האתר הרשמי](https://winmerge.org/) · [מדריך רשמי (אנגלית)](https://manual.winmerge.org/en/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20WinMerge%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id WinMerge.WinMerge` · רישיון: GPL-2.0

### Ollama

הרצת מודלי בינה מלאכותית על המחשב שלכם, בלי לשלוח נתונים החוצה.

1. פותחים את התוכנה או מסוף.
2. הפקודה ollama run עם שם מודל מורידה אותו ופותחת שיחה.
3. מתחילים ממודל קטן. מודל גדול מהזיכרון של הכרטיס הגרפי ירוץ לאט.

[האתר הרשמי](https://ollama.com/) · [מדריך רשמי (אנגלית)](https://docs.ollama.com/) · [סרטונים בעברית](https://www.youtube.com/results?search_query=%D7%9E%D7%93%D7%A8%D7%99%D7%9A%20Ollama%20%D7%91%D7%A2%D7%91%D7%A8%D7%99%D7%AA)

התקנה: `winget install -e --id Ollama.Ollama` · רישיון: MIT

</div>
