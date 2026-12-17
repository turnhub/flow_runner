defmodule FlowRunner.ExpressionContextTest do
  @moduledoc """
  Proves that a configured `FlowRunner.ExpressionContext` decides what every
  evaluation in this library runs against, and that without one a context is
  evaluated against its variables exactly as before.
  """
  # Sets application config, which is global.
  use ExUnit.Case, async: false

  alias FlowRunner.Context

  defmodule LazyClinics do
    @moduledoc false
    @behaviour FlowRunner.ExpressionContext

    @clinics [%{"city" => "Cape Town"}, %{"city" => "Durban"}]

    @impl true
    def build(%Context{vars: vars, private: private}) do
      Expression.Context.build(vars, private: private, lazy: %{"data" => &resolve/3})
    end

    defp resolve("data", [{:attribute, "clinics"} | remaining], _context),
      do: {:ok, @clinics, remaining}

    defp resolve("data", _path, _context), do: :not_found
  end

  defp context(vars, mode \\ :v3),
    do: Context.put_private(%Context{vars: vars}, :expression_mode, mode)

  defp configure(_tags) do
    Application.put_env(:flow_runner, :expression_context_module, LazyClinics)
    on_exit(fn -> Application.delete_env(:flow_runner, :expression_context_module) end)
  end

  describe "without a configured module" do
    test "expression_context/1 is the context's variables" do
      assert FlowRunner.expression_context_module() == nil
      assert FlowRunner.expression_context(context(%{"age" => "30"})) == %{"age" => "30"}
    end

    test "evaluation is unchanged" do
      assert FlowRunner.evaluate_expression("@age", context(%{"age" => "30"}, :v2)) == 30
      assert FlowRunner.evaluate_expression("@data.clinics[1].city", context(%{})) == nil
    end
  end

  describe "with a configured module" do
    setup :configure

    test "expression_context/1 is what the module builds" do
      assert %Expression.Context{vars: %{"age" => "30"}, private: %{expression_mode: :v3}} =
               FlowRunner.expression_context(context(%{"age" => "30"}))
    end

    test "evaluate_expression/2 evaluates against it" do
      assert FlowRunner.evaluate_expression("@data.clinics[1].city", context(%{})) == "Durban"
    end

    test "evaluate_expression_block/2 evaluates against it, as an exit test does" do
      assert FlowRunner.evaluate_expression_block(
               ~s|data.clinics[0].city = "Cape Town"|,
               context(%{})
             ) == true
    end

    test "evaluate_expression_as_string!/2 evaluates against it" do
      assert FlowRunner.evaluate_expression_as_string!(
               "@name, try @data.clinics[0].city or @data.unknown",
               context(%{"name" => "Thandi"})
             ) == "Thandi, try Cape Town or @data.unknown"
    end

    test "a struct is evaluated as built, whatever the mode" do
      assert FlowRunner.evaluate_expression("@age", context(%{"age" => "30"}, :v2)) == "30"
    end
  end
end
