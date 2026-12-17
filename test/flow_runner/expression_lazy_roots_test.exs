defmodule FlowRunner.ExpressionLazyRootsTest do
  @moduledoc """
  Proves that lazy roots stamped into `context.private` reach every way this
  library evaluates an expression, and that a context without them is
  evaluated exactly as before.
  """
  use ExUnit.Case, async: true

  alias FlowRunner.Context

  @clinics [%{"city" => "Cape Town", "beds" => "12"}, %{"city" => "Durban", "beds" => "40"}]

  defp resolver do
    test_pid = self()

    fn "data", path, _context ->
      send(test_pid, {:resolved, path})

      case path do
        [{:attribute, "clinics"} | remaining] -> {:ok, @clinics, remaining}
        _unknown -> :not_found
      end
    end
  end

  defp context(vars, private \\ []) do
    Enum.reduce(private, %Context{vars: vars}, fn {key, value}, context ->
      Context.put_private(context, key, value)
    end)
  end

  defp lazy_context(vars, mode \\ :v3) do
    context(vars, expression_lazy_roots: %{"data" => resolver()}, expression_mode: mode)
  end

  describe "expression_context/1" do
    test "is the bare variables when no lazy roots are stamped" do
      assert FlowRunner.expression_context(context(%{"age" => "30"})) == %{"age" => "30"}

      assert FlowRunner.expression_context(context(%{"age" => "30"}, expression_lazy_roots: %{})) ==
               %{"age" => "30"}
    end

    test "is a structured context carrying the roots and the private state" do
      assert %Expression.Context{
               vars: %{"age" => "30"},
               lazy: %{"data" => resolve},
               private: %{expression_mode: :v3}
             } = FlowRunner.expression_context(lazy_context(%{"age" => "30"}))

      assert is_function(resolve, 3)
    end

    test "normalises variables the way the stamped mode does for a bare map" do
      assert %Expression.Context{vars: %{"age" => 30}} =
               FlowRunner.expression_context(lazy_context(%{"Age" => "30"}, :v2))

      assert %Expression.Context{vars: %{"Age" => "30"}} =
               FlowRunner.expression_context(lazy_context(%{"Age" => "30"}, :v3))
    end
  end

  describe "evaluating against lazy roots" do
    test "evaluate_expression/2 hands the path to the resolver" do
      assert FlowRunner.evaluate_expression("@data.clinics[1].city", lazy_context(%{})) ==
               "Durban"

      assert_received {:resolved, [{:attribute, "clinics"}, {:key, 1}, {:attribute, "city"}]}
    end

    test "evaluate_expression_block/2 resolves a lazy path in a condition" do
      assert FlowRunner.evaluate_expression_block(
               ~s|data.clinics[0].city = "Cape Town"|,
               lazy_context(%{})
             ) == true
    end

    test "evaluate_expression_as_string!/2 renders a lazy path, and an unknown one as text" do
      context = lazy_context(%{"name" => "Thandi"})

      assert FlowRunner.evaluate_expression_as_string!(
               "@name, try @data.clinics[0].city",
               context
             ) == "Thandi, try Cape Town"

      assert FlowRunner.evaluate_expression_as_string!("@data.unknown", context) ==
               "@data.unknown"
    end

    test "ordinary variables are still read, under the stamped mode" do
      assert FlowRunner.evaluate_expression("@age", lazy_context(%{"age" => "30"}, :v2)) == 30
      assert FlowRunner.evaluate_expression("@age", lazy_context(%{"age" => "30"}, :v3)) == "30"
      refute_received {:resolved, _path}
    end
  end
end
