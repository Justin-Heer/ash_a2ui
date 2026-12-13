defmodule AshA2ui.TableDisplays.MarkedMatrixTest do
  @moduledoc """
  What a matrix has beside its cells (admin catalog 3.65): the mark, the
  evidence, the assurance, the disagreement and the receipt of each, in both
  catalogs, which cells are unknown whatever their record says, and what does
  not compile.
  """

  # Not async: capture_io(:stderr) captures a global device, and the fixture is
  # a shared ETS table.
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Ash.DataLayer.Ets
  alias AshA2ui.{ActionHandler, Dynamic, Info}
  alias AshA2ui.Dynamic.Importer

  alias AshA2ui.Test.{
    EvidencedMatrixUI,
    MarkedMatrixUI,
    MarkedResult,
    Messages,
    OwnedMatrixUI,
    SchemaHelper,
    Surface,
    ValueReceiptSource
  }

  @admin %{role: :admin}
  @reader %{role: :reader}
  @unknown %{"mark" => "unknown", "label" => "Unknown"}

  setup do
    Ets.stop(MarkedResult)
    on_exit(fn -> Ets.stop(MarkedResult) end)
  end

  defp result!(case_name, candidate, outcome, more \\ %{}) do
    values = %{case_name: case_name, candidate: candidate, outcome: outcome}
    Ash.create!(MarkedResult, Map.merge(values, Map.new(more)), authorize?: false)
  end

  defp build(ui, opts \\ []) do
    [message] = Info.build_surface(ui, Keyword.put_new(opts, :actor, @reader))
    catalogs = if opts[:catalog] == :admin_v1, do: SchemaHelper.admin_catalogs()
    SchemaHelper.assert_valid_agent_message(message, catalogs: catalogs)
    message
  end

  defp grid(ui, opts \\ [], table \\ "results"),
    do: Surface.data_model(build(ui, opts))["_matrix_" <> table]

  # The cell of a row and a column, by their headings.
  defp cell(grid, row, column) do
    at = Enum.find_index(grid["columns"], &(&1["text"] == column))
    grid["rows"] |> Enum.map(& &1["cells"]) |> Enum.find(&(hd(&1)["text"] == row)) |> Enum.at(at)
  end

  defp components(ui, opts),
    do: ui |> build(opts) |> Surface.components() |> Map.new(&{&1["id"], &1})

  defp nothing(text) do
    %{
      "text" => text,
      "recorded" => false,
      "mark" => @unknown,
      "assurance" => %{"value" => nil, "label" => "Assurance: not known"},
      "disagreement" => %{"value" => nil, "label" => "Disagreement: not known"},
      "receipt" => []
    }
  end

  @all %{
    outcome_mark: "admitted",
    outcome_assurance: 3,
    outcome_disagreement: 0.25,
    outcome_receipt: "r/1"
  }

  describe "a cell" do
    test "has what its own record says beside its text" do
      result!("dosage", "v1", "Improved", @all)
      result!("dosage", "v2", "Failed", %{outcome_mark: "proposed", outcome_receipt: "r/2"})
      grid = grid(MarkedMatrixUI)

      assert cell(grid, "dosage", "v1") == %{
               "text" => "Improved",
               "recorded" => true,
               "mark" => %{"mark" => "admitted", "label" => "Admitted"},
               "assurance" => %{"value" => 3, "label" => "Assurance: 3 of 5"},
               "disagreement" => %{"value" => 0.25, "label" => "Disagreement: 25%"},
               "receipt" => [%{"address" => "r/1"}]
             }

      assert %{"text" => "Failed", "mark" => %{"mark" => "proposed"}} =
               cell = cell(grid, "dosage", "v2")

      assert cell["assurance"]["value"] == nil
      assert cell["receipt"] == [%{"address" => "r/2"}]
    end

    test "says what the evidence for it comes to" do
      result!("dosage", nil, "Improved", %{arm: :baseline, outcome_evidence: "conflicting"})
      result!("triage", nil, "Improved", %{arm: :baseline, outcome_evidence: "sure"})
      grid = grid(EvidencedMatrixUI, [], "table")

      assert cell(grid, "dosage", "Baseline")["mark"] ==
               %{"mark" => "unknown", "label" => "Conflicting", "evidence" => "conflicting"}

      assert cell(grid, "triage", "Baseline")["mark"] == @unknown
      # An arm of the trial with no record at all.
      assert cell(grid, "dosage", "Shadow") ==
               %{"text" => "Not known", "recorded" => false, "mark" => @unknown}
    end

    test "has a mark that nobody knows as unknown" do
      result!("dosage", "v1", "Improved", %{outcome_mark: "verified"})

      assert %{"text" => "Improved", "mark" => @unknown} =
               cell(grid(MarkedMatrixUI), "dosage", "v1")
    end
  end

  describe "a cell that no record fills" do
    test "is unknown, and the same whether there is none or one that is not shown" do
      result!("dosage", "v1", "Improved", @all)
      result!("triage", "v2", "Improved", @all)
      missing = grid(MarkedMatrixUI)
      assert cell(missing, "dosage", "v2") == nothing("Not known")

      result!("dosage", "v2", "Failed", Map.put(@all, :withheld, true))
      assert grid(MarkedMatrixUI) == missing
      assert cell(grid(MarkedMatrixUI, actor: @admin), "dosage", "v2")["text"] == "Failed"
    end

    test "is unknown after a search and on another page" do
      for rank <- 1..21,
          do: result!("case #{rank}", "v#{rem(rank, 2)}", "Improved", %{rank: rank})

      message = build(MarkedMatrixUI)
      grid = Surface.data_model(message)["_matrix_results"]
      assert length(grid["rows"]) == 20

      call =
        Messages.call("query", "marked_matrix", %{
          "component" => "results",
          "query" => Map.put(Surface.data_model(message)["query"], "page", 2)
        })

      assert {:ok, messages} = ActionHandler.handle(MarkedMatrixUI, call, actor: @reader)

      assert [grid] =
               for(
                 %{"updateDataModel" => %{"path" => "/_matrix_results", "value" => grid}} <-
                   messages,
                 do: grid
               )

      assert %{"mark" => @unknown, "assurance" => %{"value" => nil}} = cell(grid, "case 21", "v1")
    end

    test "is in the grid, and its marks are not in the records as well" do
      result!("dosage", "v1", "Improved", @all)
      message = build(MarkedMatrixUI)
      model = Surface.data_model(message)

      call =
        Messages.call("query", "marked_matrix", %{
          "component" => "results",
          "query" => model["query"]
        })

      assert {:ok, messages} = ActionHandler.handle(MarkedMatrixUI, call, actor: @reader)

      assert [refreshed] =
               for(
                 %{"updateDataModel" => %{"path" => "/records", "value" => records}} <- messages,
                 do: records
               )

      assert refreshed == model["records"]
      assert [%{"outcome" => "Improved"} = row] = refreshed
      assert for({"_" <> _ = key, _} <- row, key =~ "outcome", do: key) == []
    end
  end

  describe "a cell whose record does not settle it" do
    test "is unknown with two records, and shows neither" do
      result!("dosage", "v1", "Improved", @all)
      result!("dosage", "v1", "Failed", @all)
      assert cell(grid(MarkedMatrixUI), "dosage", "v1") == nothing("More than one record")
    end

    test "does not count a record that the reader may not see" do
      result!("dosage", "v1", "Improved", @all)
      alone = grid(MarkedMatrixUI)
      result!("dosage", "v1", "Failed", Map.put(@all, :withheld, true))
      assert grid(MarkedMatrixUI) == alone
    end

    test "is unknown under a value that the reader may not see" do
      result!("dosage", "v1", "Improved", Map.put(@all, :sealed, true))
      cell = cell(grid(MarkedMatrixUI), "dosage", "v1")

      assert cell == %{nothing("Hidden") | "receipt" => [%{"address" => "r/1"}]}
      refute inspect(build(MarkedMatrixUI)) =~ "Improved"
      assert cell(grid(MarkedMatrixUI, actor: @admin), "dosage", "v1")["text"] == "Improved"
    end

    test "is unknown without a value, unless its record vouches for that" do
      result!("dosage", "v1", nil, %{outcome_mark: "admitted"})
      result!("dosage", "v2", nil)
      result!("dosage", "v3", "  ")
      grid = grid(MarkedMatrixUI)

      assert %{"text" => "No value", "recorded" => false, "mark" => %{"mark" => "admitted"}} =
               cell(grid, "dosage", "v1")

      assert cell(grid, "dosage", "v2") == nothing("Not known")
      assert cell(grid, "dosage", "v3") == nothing("Not known")
    end

    test "is unknown where its row is one that the reader may not see" do
      result!("dosage", "v1", "Improved", %{owner: "ana", outcome_mark: "admitted"})
      result!("triage", "v1", "Failed", %{owner: "bo", outcome_mark: "admitted"})
      # An owner of the name that a hidden one is shown by.
      result!("other", "v1", "Improved", %{owner: nil, outcome_mark: "admitted"})
      grid = grid(OwnedMatrixUI, [], "by_owner")

      assert [%{"text" => "Hidden", "recorded" => false}, hidden] =
               grid["rows"] |> hd() |> Map.fetch!("cells")

      assert hidden == %{"text" => "Not known", "recorded" => false, "mark" => @unknown}
      assert length(grid["rows"]) == 1

      seen = grid(OwnedMatrixUI, [actor: @admin], "by_owner")

      assert Enum.map(seen["rows"], &hd(&1["cells"])["text"]) |> Enum.sort() ==
               ["No value", "ana", "bo"]

      assert cell(seen, "ana", "v1")["mark"]["mark"] == "admitted"
    end

    test "is unknown under a mark that is computed from what the reader may not see" do
      result!("dosage", "v1", "Improved", %{owner: "ana"})
      assert cell(grid(OwnedMatrixUI, [], "by_case"), "dosage", "v1")["mark"] == @unknown

      assert cell(grid(OwnedMatrixUI, [actor: @admin], "by_case"), "dosage", "v1")["mark"]["mark"] ==
               "admitted"
    end
  end

  describe "the composition" do
    test "of the admin catalog is one element, bound whole" do
      result!("dosage", "v1", "Improved", @all)
      components = components(MarkedMatrixUI, catalog: :admin_v1)

      assert %{
               "component" => "matrixGrid",
               "label" => "Results",
               "matrix" => %{"@path" => "/_matrix_results"},
               "beside" => ["mark", "assurance", "disagreement", "receipt"],
               "receipt" => %{
                 "label" => "Receipt for Outcome",
                 "action" => "context_select",
                 "context" => %{"context" => "receipt"} = context
               }
             } = Enum.find(Map.values(components), &(&1["component"] == "matrixGrid"))

      # The element adds the address of the cell.
      refute Map.has_key?(context, "value")
      refute Enum.any?(components, fn {id, _} -> id =~ "_cell" end)
    end

    test "of the basic catalog says under each cell what is beside it" do
      result!("dosage", "v1", "Improved", @all)
      components = components(MarkedMatrixUI, [])
      [cell] = for {id, %{"component" => "Column"} = cell} <- components, id =~ "_cell", do: cell

      assert [
               %{"text" => %{"@path" => "text"}},
               %{"text" => %{"@path" => "mark/label"}},
               %{"text" => %{"@path" => "assurance/label"}},
               %{"text" => %{"@path" => "disagreement/label"}},
               %{
                 "component" => "List",
                 "children" => %{"path" => "receipt", "componentId" => button}
               }
             ] = Enum.map(cell["children"], &components[&1])

      assert %{"component" => "Button"} = components[button]
      assert inspect(components[button]["action"]) =~ ~s("value" => %{"@path" => "address"})
    end

    test "has the mark of each cell where none is declared" do
      source = fn body ->
        """
        defmodule AshA2ui.Test.Tested#{System.unique_integer([:positive])} do
          use AshA2ui.Standalone

          a2ui do
            for_resource AshA2ui.Test.MarkedResult
            component :table, :results do
              fields [:case_name, :candidate, :outcome]
              display :matrix
              row_field :case_name
              column_field :candidate
              cell_field :outcome
              #{body}
            end
          end
        end
        """
      end

      [{ui, _binary}] = Code.compile_string(source.("cell_assurance {:calc, :outcome_assurance}"))
      result!("dosage", "v1", "Improved", @all)
      result!("triage", "v2", "Improved", @all)
      grid = grid(ui)

      # Without a mark of its own a value needs none, and a missing one has it.
      refute Map.has_key?(cell(grid, "dosage", "v1"), "mark")
      assert cell(grid, "dosage", "v2")["mark"] == @unknown

      components = components(ui, [])
      assert Enum.any?(Map.values(components), &(&1["text"] == %{"@path" => "mark/label"}))
    end
  end

  describe "the receipt of a cell" do
    defp choose(address, actor) do
      call =
        Messages.call("context_select", "marked_matrix", %{
          "context" => "receipt",
          "value" => address
        })

      assert {:ok, messages} = ActionHandler.handle(MarkedMatrixUI, call, actor: actor)

      Enum.find_value(messages, fn
        %{"updateDataModel" => %{"path" => "/receipt/why", "value" => value}} -> value
        _other -> nil
      end)
    end

    test "is the source's to give, to this reader, whatever address is sent" do
      test = self()

      explain = fn address, opts ->
        send(test, {:asked, address, opts[:actor].role})

        if address == "r/1",
          do: {:ok, ValueReceiptSource.receipt(address)},
          else: {:error, ValueReceiptSource.receipt(address, %{steps: []})}
      end

      reader = Map.put(@reader, :explain, explain)
      assert %{"status" => "complete", "address" => "r/1"} = choose("r/1", reader)
      assert_received {:asked, "r/1", :reader}

      # One that no cell of this reader has: the source refuses it, as it does anywhere.
      assert %{"status" => status, "steps" => []} = choose("r/of-a-withheld-record", reader)
      assert status != "complete"
      assert_received {:asked, "r/of-a-withheld-record", :reader}
    end
  end

  describe "a composed surface" do
    @allowed [allowlist: Dynamic.allowlist([MarkedResult])]
    @matrix %{
      "kind" => "table",
      "name" => "results",
      "fields" => ["case_name", "candidate", "outcome"],
      "display" => "matrix",
      "row_field" => "case_name",
      "column_field" => "candidate",
      "cell_field" => "outcome"
    }

    defp resolve(more, matrix \\ @matrix),
      do:
        Dynamic.resolve(
          %{"resource" => "MarkedResult", "components" => [Map.merge(matrix, more)]},
          [surface_id: "s"] ++ @allowed
        )

    test "shows the marks that the record gives its cells" do
      result!("dosage", "v1", "Improved", @all)

      assert {:ok, surface} =
               resolve(%{
                 "cell_mark" => %{"calc" => "outcome_mark"},
                 "cell_assurance" => %{"calc" => "outcome_assurance"}
               })

      grid = Surface.data_model(Dynamic.build_surface(surface, actor: @reader))["_matrix_results"]
      assert %{"mark" => %{"mark" => "admitted"}} = cell(grid, "dosage", "v1")
    end

    test "can neither choose a mark nor borrow another value's" do
      for option <- ~w(mark evidence assurance disagreement) do
        path = "components[0].cell_#{option}"

        assert {:error, [%{path: ^path, message: message}]} =
                 resolve(%{"cell_#{option}" => %{"calc" => "owner_mark"}})

        assert message =~ "only show the value's own #{option}, from outcome_#{option}"
        assert {:error, [%{path: ^path}]} = resolve(%{"cell_#{option}" => "admitted"})
      end

      assert {:error, [%{path: "components[0].cell_receipt", message: message}]} =
               resolve(%{"cell_receipt" => true})

      assert message =~ ~s(must be {"calc": "<field>"})
    end

    test "is imported with what it has, and without what a spec cannot say" do
      assert {:ok, spec, rejections} = Importer.import(MarkedMatrixUI)
      [table | _rest] = spec["components"]
      assert table["cell_mark"] == %{"calc" => "outcome_mark"}
      assert table["cell_disagreement"] == %{"calc" => "outcome_disagreement"}
      # Its receipt is a source of the host's, and goes with it.
      refute Map.has_key?(table, "cell_receipt")
      assert "cell_receipt" in Enum.map(rejections, & &1.feature)

      assert {:ok, spec, rejections} = Importer.import(OwnedMatrixUI)
      assert [%{"cell_mark" => _own}, foreign] = spec["components"]
      refute Map.has_key?(foreign, "cell_mark")
      assert [%{reason: reason}] = Enum.filter(rejections, &(&1.feature == "cell_mark"))
      assert reason =~ "own mark, from outcome_mark"
    end
  end

  describe "does not compile" do
    defp matrix(more, options \\ []) do
      fields = options[:fields] || [:case_name, :candidate, :outcome]
      display = options[:display] || :matrix

      quote do
        component :table, :results do
          fields unquote(fields)
          display unquote(display)

          unquote(
            if display == :matrix do
              quote do
                row_field :case_name
                column_field :candidate
                cell_field :outcome
              end
            end
          )

          unquote(more)
        end
      end
    end

    defp field(name, more) do
      quote do
        field unquote(name) do
          unquote(more)
        end
      end
    end

    defp receipts do
      quote do
        context :receipt do
          resource AshA2ui.Receipt.Address
          picker false
        end

        component :receipt, :why do
          context :receipt
          source ValueReceiptSource
        end
      end
    end

    defp compile(parts) do
      name = Module.concat(__MODULE__, "Case#{System.unique_integer([:positive])}")

      capture_io(:stderr, fn ->
        Code.compile_quoted(
          quote do
            defmodule unquote(name) do
              use AshA2ui.Standalone

              a2ui do
                for_resource MarkedResult
                unquote({:__block__, [], parts})
              end
            end
          end
        )
      end)
    end

    @mark quote(do: cell_mark({:calc, :outcome_mark}))
    @evidence quote(do: cell_evidence({:calc, :outcome_evidence}))
    @receipt quote(do: cell_receipt({:calc, :outcome_receipt}))

    test "what is sound does" do
      for parts <- [
            [matrix(@mark)],
            [matrix(@evidence)],
            [receipts(), matrix(@receipt)],
            # The same of the field and of the cells.
            [matrix(@mark), field(:outcome, quote(do: mark({:calc, :outcome_mark})))]
          ] do
        assert compile(parts) == ""
      end
    end

    test "a mark and evidence, which decides a mark itself" do
      assert compile([matrix({:__block__, [], [@mark, @evidence]})]) =~
               ~r/cell_evidence.*declares `cell_mark` and `cell_evidence`, which decides a mark itself/s
    end

    test "any of them without a matrix" do
      for option <- ~w(cell_mark cell_evidence cell_assurance cell_disagreement cell_receipt)a do
        assert compile([
                 receipts(),
                 matrix({option, [], [{:calc, :outcome_mark}]}, display: :list)
               ]) =~
                 "#{option} is only supported with display :matrix"
      end
    end

    test "one that is no field of the record" do
      for {option, value} <- [cell_mark: :admitted, cell_receipt: true, cell_evidence: "x"] do
        assert_raise Spark.Error.DslError, ~r/#{option}/, fn ->
          compile([matrix({option, [], [value]})])
        end
      end

      for option <- ~w(cell_mark cell_evidence cell_assurance cell_disagreement)a,
          name <- [:nope, :secret] do
        assert compile([matrix({option, [], [{:calc, name}]})]) =~
                 ~r/of :outcome is read from :#{name}, which is not a public attribute/
      end

      assert compile([receipts(), matrix(quote(do: cell_receipt({:calc, :nope})))]) =~
               ~r/the receipt of :outcome reads its address from "nope"/
    end

    test "a field with a mark that its cells do not have" do
      for {more, declared} <- [
            {nil, quote(do: mark(:admitted))},
            {@mark, quote(do: mark(:admitted))},
            {@mark, quote(do: assurance({:calc, :outcome_assurance}))}
          ] do
        assert compile([matrix(more), field(:outcome, declared)]) =~
                 ~r/:outcome declares a `\w+`, and a :matrix table that does not declare the same/
      end

      assert compile([matrix(@mark), field(:case_name, quote(do: mark(:admitted)))]) =~
               ~r/:case_name declares a `mark`, and a :matrix table/
    end

    test "a receipt with nothing to open, or with nothing to press" do
      assert compile([matrix(@receipt)]) =~ ~r/cell_receipt/

      assert compile([receipts(), matrix(nil), field(:outcome, quote(do: receipt(true)))]) =~
               ~r/a :matrix table puts a receipt beside its cells, where it declares `cell_receipt`/
    end

    test "actions on the rows of a marked matrix" do
      assert compile([matrix({:__block__, [], [@mark, quote(do: row_actions([:destroy]))]})]) =~
               ~r/row_actions/
    end
  end
end
