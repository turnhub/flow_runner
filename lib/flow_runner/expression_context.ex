defmodule FlowRunner.ExpressionContext do
  @moduledoc """
  Lets a consumer decide what expressions are evaluated against.

  By default an expression is evaluated against `context.vars`, a plain map.
  That is all some consumers need. Others want more than a map can carry: an
  `Expression.Context` struct with private state for their callbacks, or with
  lazy roots, so that data too large or too volatile to copy into every
  context can still be read from an expression.

  Such a consumer implements this behaviour and names the module in config:

      config :flow_runner, expression_context_module: MyApp.Expressions

  `build/1` is then called for every evaluation this library makes: exit
  tests, block configuration and templates alike.

  ## Example

      defmodule MyApp.Expressions do
        @behaviour FlowRunner.ExpressionContext

        @impl true
        def build(%FlowRunner.Context{vars: vars, private: private}) do
          Expression.Context.build(vars,
            private: private,
            lazy: %{"data" => &MyApp.Data.resolve/3}
          )
        end
      end

  ## Normalisation is yours when you return a struct

  The expression library normalises a plain map of variables according to the
  evaluation mode (see `FlowRunner.expression_opts/1`), but takes an
  `Expression.Context` struct as it is given. An implementation that returns a
  struct and wants the `:v2` behaviour passes `lowercase_keys: true,
  coerce_strings: true` to `Expression.Context.build/2` itself.

  Callbacks receive whatever `build/1` returns as their context argument.
  """

  @callback build(FlowRunner.Context.t()) :: map() | Expression.Context.t()
end
