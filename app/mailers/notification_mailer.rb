class NotificationMailer < ApplicationMailer
  def chat_message(user, message)
    @user = user
    @message = message
    @room = message.chat_room

    # Sprache des Empfängers verwenden, nicht die des Absenders.
    I18n.with_locale(user.notification_locale) do
      mail to: user.email_address, subject: t(".subject", room: @room.name)
    end
  end
end
