defmodule Kanta.Translations.CacheFlushTest do
  @moduledoc """
  A write to a locale or an application source drops what the cache kept of it,
  as translation and message writes do, so the next read sees the write.
  """
  use Kanta.Test.DataCase, async: false

  alias Kanta.Cache
  alias Kanta.Translations

  setup do
    Cache.delete_all!()
    :ok
  end

  test "updating a locale drops the cached locale" do
    {:ok, locale} =
      Translations.create_locale(%{
        native_name: "Français",
        name: "French",
        iso639_code: "fr",
        plurals_header: "nplurals=2; plural=(n > 1);"
      })

    assert {:ok, %{plurals_header: "nplurals=2; plural=(n > 1);"}} =
             Translations.get_locale(filter: [iso639_code: "fr"])

    {:ok, _locale} =
      Translations.update_locale(locale, %{plurals_header: "nplurals=1; plural=0;"})

    assert {:ok, %{plurals_header: "nplurals=1; plural=0;"}} =
             Translations.get_locale(filter: [iso639_code: "fr"])
  end

  describe "a plural translation" do
    setup do
      {:ok, locale} =
        Translations.create_locale(%{
          native_name: "Français",
          name: "French",
          iso639_code: "fr",
          plurals_header: "nplurals=2; plural=(n > 1);"
        })

      {:ok, domain} = Translations.create_domain(%{name: "default"})

      {:ok, message} =
        Translations.create_message(%{
          message_type: :plural,
          msgid: "%{count} items",
          domain_id: domain.id
        })

      Cache.delete_all!()

      %{
        attrs: %{locale_id: locale.id, message_id: message.id, nplural_index: 1},
        filter: [locale_id: locale.id, message_id: message.id, nplural_index: 1]
      }
    end

    test "created after a lookup missed it is found by the next lookup", %{
      attrs: attrs,
      filter: filter
    } do
      assert {:error, :plural_translation, :not_found} =
               Translations.get_plural_translation(filter: filter)

      {:ok, _translation} =
        Translations.create_plural_translation(Map.put(attrs, :translated_text, "éléments"))

      assert {:ok, %{translated_text: "éléments"}} =
               Translations.get_plural_translation(filter: filter)
    end

    test "updated after a lookup is read anew", %{attrs: attrs, filter: filter} do
      {:ok, translation} =
        Translations.create_plural_translation(Map.put(attrs, :translated_text, "éléments"))

      assert {:ok, %{translated_text: "éléments"}} =
               Translations.get_plural_translation(filter: filter)

      {:ok, _translation} =
        Translations.update_plural_translation(translation, %{translated_text: "articles"})

      assert {:ok, %{translated_text: "articles"}} =
               Translations.get_plural_translation(filter: filter)
    end
  end

  test "updating an application source drops the cached application source" do
    {:ok, source} = Translations.create_application_source(%{name: "web"})

    assert {:ok, %{description: nil}} =
             Translations.get_application_source(filter: [id: source.id])

    {:ok, _source} = Translations.update_application_source(source, %{description: "The site"})

    assert {:ok, %{description: "The site"}} =
             Translations.get_application_source(filter: [id: source.id])
  end
end
