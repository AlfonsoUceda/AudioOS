module VoicePreviews
  # What a voice says when nobody asks for a text of their own. Short, because it is paid for.
  module Sample
    ENGLISH = "Good morning. This is how I sound when I read your script."
    TEXTS = {
      "de" => "Guten Morgen. So klinge ich, wenn ich Ihren Text lese.",
      "en" => ENGLISH,
      "es" => "Buenos días. Así sueno cuando leo tu guion.",
      "fr" => "Bonjour. Voici ma voix quand je lis votre texte.",
      "it" => "Buongiorno. Ecco come suono quando leggo il tuo testo.",
      "pt" => "Bom dia. É assim que eu soo quando leio o seu texto."
    }.freeze

    # language is a tag such as "es-ES", or nil.
    def self.for(language) = TEXTS.fetch(language.to_s.split("-").first, ENGLISH)
  end
end
