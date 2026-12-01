namespace :push do
  desc "Erzeugt ein VAPID-Schlüsselpaar für Push-Benachrichtigungen (privaten Schlüssel geheim halten)"
  task keys: :environment do
    key = WebPush.generate_key
    puts "VAPID_PUBLIC_KEY=#{key.public_key}"
    puts "VAPID_PRIVATE_KEY=#{key.private_key}"
  end
end
