# Schlüssel für verschlüsselte Spalten (z. B. das ATSX-Passwort in users.atsx_password).
# Sie werden aus dem secret_key_base abgeleitet, auf dem Server also aus dem RAILS_MASTER_KEY.
# Ändert sich dieser Schlüssel, lassen sich bestehende verschlüsselte Werte nicht mehr lesen
# und müssen neu eingegeben werden.
generator = Rails.application.key_generator
encryption = Rails.application.config.active_record.encryption
encryption.primary_key = generator.generate_key("active_record_encryption primary key").unpack1("H*")
encryption.deterministic_key = generator.generate_key("active_record_encryption deterministic key").unpack1("H*")
encryption.key_derivation_salt = generator.generate_key("active_record_encryption key derivation salt").unpack1("H*")
