defmodule Kanta.CacheTest do
  use ExUnit.Case, async: false

  alias Kanta.Cache
  alias Nebulex.Event.CacheEntryEvent

  setup do
    Cache.Primary.subscribe!(partition: 0)
    :ok
  end

  defp elsewhere(fun), do: fun |> Task.async() |> Task.await()

  test "a key names its filters whatever order they come in" do
    assert Cache.generate_cache_key("plural_translation",
             filter: [locale_id: 1, message_id: 2, nplural_index: 0],
             preloads: [:locale]
           ) ==
             Cache.generate_cache_key("plural_translation",
               preloads: [:locale],
               filter: [nplural_index: 0, message_id: 2, locale_id: 1]
             )
  end

  test "a key keeps the order of a filter's repeated field" do
    refute Cache.generate_cache_key("plural_translation", filter: [id: 10, id: 20]) ==
             Cache.generate_cache_key("plural_translation", filter: [id: 20, id: 10])
  end

  test "a node's fills and changes stay on it" do
    elsewhere(fn -> Cache.put!({__MODULE__, :filled}, "text") end)
    elsewhere(fn -> Cache.put!({__MODULE__, :filled}, "other text") end)

    refute_receive %CacheEntryEvent{}
  end

  test "a deletion goes out to the other nodes" do
    elsewhere(fn -> Cache.put!({__MODULE__, :deleted}, "text") end)
    elsewhere(fn -> Cache.delete!({__MODULE__, :deleted}) end)

    assert_receive %CacheEntryEvent{type: :deleted, target: {:key, {__MODULE__, :deleted}}}
    refute_receive %CacheEntryEvent{}
  end

  test "a flush goes out to the other nodes, even from a node holding nothing" do
    Cache.delete_all!()
    elsewhere(&Cache.flush!/0)

    assert_receive %CacheEntryEvent{type: :deleted, target: {:q, nil}}
    refute_receive %CacheEntryEvent{}
    assert Cache.count_all!() == 0
  end
end
