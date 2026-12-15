#!/usr/bin/env osascript -l JavaScript
//
// Bakkal parola yardımcısı (askpass).
//
// Bir brew işlemi yönetici yetkisi istediğinde `sudo -A` tarafından çağrılır (SUDO_ASKPASS
// ortam değişkeni Shell.swift'te kurulur). Parola penceresini gösterir, yazılanı sudo için
// standart çıktıya basar.
//
// Kullanıcı parolayı doğrudan bu pencereye yazar; parola uygulamanın belleğinden, argümanlarından
// ya da diskinden geçmez, buradan doğrudan sudo'ya gider.
//
// Hangi uygulamanın sorduğu belli olsun diye pencere Bakkal'ın simgesini gösterir. Bakkal
// simgesini Application Support klasörüne yazar (AskpassIcon.swift, VeriYolu); yol burada yeniden
// hesaplanır, çünkü sudo yardımcının ortamını temizler. Simge yoksa sistemin uyarı simgesi çıkar.

ObjC.import('stdlib')      // $.exit
ObjC.import('Foundation')  // yol ve dosya varlığı

const app = Application.currentApplication()
app.includeStandardAdditions = true

const appSupport = $.NSSearchPathForDirectoriesInDomains($.NSApplicationSupportDirectory, $.NSUserDomainMask, true).js[0].js
const iconPath = appSupport + '/Bakkal/prompt-icon.png'
const iconExists = $.NSFileManager.defaultManager.fileExistsAtPath(iconPath)

const options = {
  withTitle: 'Bakkal',
  defaultAnswer: '',
  buttons: ['Vazgeç', 'Tamam'],
  defaultButton: 'Tamam',
  cancelButton: 'Vazgeç',
  hiddenAnswer: true,
  withIcon: iconExists ? Path(iconPath) : 'caution',
}

try {
  const result = app.displayDialog(
    'Bakkal\'ın devam etmesi için yönetici izni gerekiyor.\n\nİzin vermek için Mac\'inizin giriş parolasını girin:',
    options
  )
  // Yalnız kullanıcı onaylarsa buraya gelinir: cancelButton ("Vazgeç") ve Esc hata fırlatır.
  // Dönen değer betiğin standart çıktısıdır; sudo onu okur.
  result.textReturned
} catch (e) {
  // Vazgeçildi: sıfırdan farklı çıkış, sudo boş parolayla yeniden denemek yerine durur.
  $.exit(255)
}
