-module(mond_json_helpers).
-export([parse/1, stringify/1]).

%% Use a map accumulator explicitly: OTP's default list accumulator may
%% resolve duplicate keys in the opposite order. Keys remain binaries.
parse(Text) ->
    try json:decode(Text, ok, #{
            object_start => fun(_) -> #{} end,
            object_push => fun(Key, Item, Acc) -> Acc#{Key => Item} end,
            object_finish => fun(Acc, Outer) -> {Acc, Outer} end
        }) of
        {Value, _, Rest} ->
            case whitespace_only(Rest) of
                true -> {ok, from_erlang(Value)};
                false -> invalid_json(trailing_content)
            end
    catch
        %% Only malformed input is a decoding failure. Unexpected errors and
        %% failures in the conversion above must propagate to the caller.
        error:unexpected_end -> invalid_json(unexpected_end);
        error:{invalid_byte, _} = Reason -> invalid_json(Reason);
        error:{unexpected_sequence, _} = Reason -> invalid_json(Reason)
    end.

invalid_json(Reason) ->
    Message = iolist_to_binary(io_lib:format("~tp", [Reason])),
    {error, {decodeerror, [], {invalidjson, Message}}}.

whitespace_only(<<>>) -> true;
whitespace_only(<<C, Rest/binary>>) when C =:= 32; C =:= 9; C =:= 10; C =:= 13 ->
    whitespace_only(Rest);
whitespace_only(_) -> false.

stringify(Value) ->
    iolist_to_binary(json:encode(to_erlang(Value))).

from_erlang(null) -> null;
from_erlang(Value) when is_boolean(Value) -> {boolean, Value};
from_erlang(Value) when is_integer(Value) -> {integer, Value};
from_erlang(Value) when is_float(Value) -> {float, Value};
from_erlang(Value) when is_binary(Value) -> {string, Value};
from_erlang(Value) when is_list(Value) -> {array, [from_erlang(Item) || Item <- Value]};
from_erlang(Value) when is_map(Value) ->
    {object, maps:map(fun(_, Item) -> from_erlang(Item) end, Value)}.

to_erlang(null) -> null;
to_erlang({boolean, Value}) -> Value;
to_erlang({integer, Value}) -> Value;
to_erlang({float, Value}) -> Value;
to_erlang({string, Value}) -> Value;
to_erlang({array, Values}) -> [to_erlang(Item) || Item <- Values];
to_erlang({object, Values}) -> maps:map(fun(_, Item) -> to_erlang(Item) end, Values).
