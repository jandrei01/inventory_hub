defmodule InventoryHubWeb.ReportLive do
  use InventoryHubWeb, :live_view

  alias InventoryHub.Inventory

  @impl true
  def mount(_params, _session, socket) do
    today = Date.utc_today()
    from_date = Date.beginning_of_month(today)
    to_date = today

    {:ok,
     socket
     |> assign(:page_title, "Reports")
     |> assign(:from_date, Date.to_string(from_date))
     |> assign(:to_date, Date.to_string(to_date))
     |> assign(:tab, "overview")
     |> load_report_data(from_date, to_date)}
  end

  @impl true
  def handle_event("filter", %{"from" => from, "to" => to}, socket) do
    from_date = Date.from_iso8601!(from)
    to_date = Date.from_iso8601!(to)

    {:noreply,
     socket
     |> assign(:from_date, from)
     |> assign(:to_date, to)
     |> load_report_data(from_date, to_date)}
  end

  def handle_event("tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, tab: tab)}
  end

  def handle_event("export_products_csv", _, socket) do
    csv = Inventory.products_to_csv()
    {:noreply, push_event(socket, "download", %{content: csv, filename: "products_report.csv"})}
  end

  def handle_event("export_movements_csv", _, socket) do
    from_dt = DateTime.new!(Date.from_iso8601!(socket.assigns.from_date), ~T[00:00:00], "Etc/UTC")
    to_dt = DateTime.new!(Date.from_iso8601!(socket.assigns.to_date), ~T[23:59:59], "Etc/UTC")

    csv = Inventory.stock_movements_to_csv(from: from_dt, to: to_dt)

    {:noreply,
     push_event(socket, "download", %{content: csv, filename: "stock_movements_report.csv"})}
  end

  def handle_event("print_report", _, socket) do
    {:noreply, push_event(socket, "print", %{})}
  end

  defp load_report_data(socket, from_date, to_date) do
    from_dt = DateTime.new!(from_date, ~T[00:00:00], "Etc/UTC")
    to_dt = DateTime.new!(to_date, ~T[23:59:59], "Etc/UTC")

    summary = Inventory.stock_movements_summary(from_dt, to_dt)
    top_products = Inventory.top_products_by_movement()
    low_stock = Inventory.low_stock_products()
    stats = Inventory.dashboard_stats()

    all_products = Inventory.list_products()

    category_breakdown =
      all_products
      |> Enum.group_by(fn p -> if p.category, do: p.category.name, else: "Uncategorized" end)
      |> Enum.map(fn {name, products} ->
        %{
          name: name,
          count: length(products),
          total_stock: Enum.sum(Enum.map(products, & &1.quantity)),
          total_value:
            Enum.reduce(products, Decimal.new(0), fn p, acc ->
              Decimal.add(acc, Decimal.mult(p.unit_price, Decimal.new(p.quantity)))
            end)
        }
      end)
      |> Enum.sort_by(& &1.name)

    socket
    |> assign(:summary, summary)
    |> assign(:top_products, top_products)
    |> assign(:low_stock, low_stock)
    |> assign(:stats, stats)
    |> assign(:category_breakdown, category_breakdown)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="space-y-6" id="reports-page" phx-hook="Download">
        <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
          <h1 class="text-3xl font-bold">Reports</h1>
          <div class="flex gap-2">
            <button class="btn btn-outline btn-sm" phx-click="export_products_csv">
              <.icon name="hero-arrow-down-tray-micro" class="size-4" /> Products CSV
            </button>
            <button class="btn btn-outline btn-sm" phx-click="export_movements_csv">
              <.icon name="hero-arrow-down-tray-micro" class="size-4" /> Movements CSV
            </button>
            <button class="btn btn-outline btn-sm" phx-click="print_report">
              <.icon name="hero-printer-micro" class="size-4" /> Print / PDF
            </button>
          </div>
        </div>

        <!-- Date Range Filter -->
        <form phx-change="filter" class="flex flex-wrap items-end gap-4">
          <div class="form-control">
            <label class="label"><span class="label-text">From</span></label>
            <input type="date" name="from" value={@from_date} class="input input-bordered input-sm" />
          </div>
          <div class="form-control">
            <label class="label"><span class="label-text">To</span></label>
            <input type="date" name="to" value={@to_date} class="input input-bordered input-sm" />
          </div>
        </form>

        <!-- Tabs -->
        <div role="tablist" class="tabs tabs-bordered">
          <button
            role="tab"
            class={["tab", @tab == "overview" && "tab-active"]}
            phx-click="tab"
            phx-value-tab="overview"
          >
            Overview
          </button>
          <button
            role="tab"
            class={["tab", @tab == "categories" && "tab-active"]}
            phx-click="tab"
            phx-value-tab="categories"
          >
            By Category
          </button>
          <button
            role="tab"
            class={["tab", @tab == "low_stock" && "tab-active"]}
            phx-click="tab"
            phx-value-tab="low_stock"
          >
            Low Stock
          </button>
        </div>

        <!-- Overview Tab -->
        <div :if={@tab == "overview"} class="space-y-6" id="report-printable">
          <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
            <div class="stat bg-base-200 rounded-box shadow">
              <div class="stat-title">Stock In (Period)</div>
              <div class="stat-value text-success">{Map.get(@summary, "in", 0)}</div>
              <div class="stat-desc">units received</div>
            </div>
            <div class="stat bg-base-200 rounded-box shadow">
              <div class="stat-title">Stock Out (Period)</div>
              <div class="stat-value text-warning">{Map.get(@summary, "out", 0)}</div>
              <div class="stat-desc">units dispatched</div>
            </div>
            <div class="stat bg-base-200 rounded-box shadow">
              <div class="stat-title">Total Inventory Value</div>
              <div class="stat-value text-sm">
                ₱{Decimal.round(@stats.total_value, 2) |> Decimal.to_string(:normal)}
              </div>
            </div>
          </div>

          <!-- Top Products -->
          <div class="card bg-base-200 shadow">
            <div class="card-body">
              <h2 class="card-title">Top Products by Movement</h2>
              <%= if Enum.empty?(@top_products) do %>
                <p class="text-base-content/60">No movements recorded yet.</p>
              <% else %>
                <div class="overflow-x-auto">
                  <table class="table">
                    <thead>
                      <tr>
                        <th>#</th>
                        <th>Product</th>
                        <th>SKU</th>
                        <th>Total Movements</th>
                      </tr>
                    </thead>
                    <tbody>
                      <tr :for={{product, idx} <- Enum.with_index(@top_products, 1)} class="hover">
                        <td>{idx}</td>
                        <td class="font-medium">{product.name}</td>
                        <td><code>{product.sku}</code></td>
                        <td>{product.total_movements}</td>
                      </tr>
                    </tbody>
                  </table>
                </div>
              <% end %>
            </div>
          </div>
        </div>

        <!-- Categories Tab -->
        <div :if={@tab == "categories"} class="space-y-6">
          <div class="card bg-base-200 shadow">
            <div class="card-body">
              <h2 class="card-title">Inventory by Category</h2>
              <div class="overflow-x-auto">
                <table class="table">
                  <thead>
                    <tr>
                      <th>Category</th>
                      <th>Products</th>
                      <th>Total Stock</th>
                      <th>Total Value</th>
                    </tr>
                  </thead>
                  <tbody>
                    <tr :if={Enum.empty?(@category_breakdown)}>
                      <td colspan="4" class="text-center text-base-content/60 py-8">
                        No data available.
                      </td>
                    </tr>
                    <tr :for={cat <- @category_breakdown} class="hover">
                      <td class="font-medium">{cat.name}</td>
                      <td>{cat.count}</td>
                      <td>{cat.total_stock}</td>
                      <td>₱{Decimal.round(cat.total_value, 2) |> Decimal.to_string(:normal)}</td>
                    </tr>
                  </tbody>
                </table>
              </div>
            </div>
          </div>
        </div>

        <!-- Low Stock Tab -->
        <div :if={@tab == "low_stock"} class="space-y-6">
          <div class="card bg-base-200 shadow">
            <div class="card-body">
              <h2 class="card-title text-error">
                <.icon name="hero-exclamation-triangle" class="size-5" />
                Low Stock Products ({length(@low_stock)})
              </h2>
              <div class="overflow-x-auto">
                <table class="table">
                  <thead>
                    <tr>
                      <th>SKU</th>
                      <th>Product</th>
                      <th>Category</th>
                      <th>Current Stock</th>
                      <th>Reorder Level</th>
                      <th>Deficit</th>
                    </tr>
                  </thead>
                  <tbody>
                    <tr :if={Enum.empty?(@low_stock)}>
                      <td colspan="6" class="text-center text-base-content/60 py-8">
                        All products are well stocked.
                      </td>
                    </tr>
                    <tr :for={product <- @low_stock} class="hover">
                      <td><code>{product.sku}</code></td>
                      <td class="font-medium">{product.name}</td>
                      <td>{if product.category, do: product.category.name, else: "-"}</td>
                      <td><span class="badge badge-error">{product.quantity}</span></td>
                      <td>{product.reorder_level}</td>
                      <td class="text-error font-bold">{product.reorder_level - product.quantity}</td>
                    </tr>
                  </tbody>
                </table>
              </div>
            </div>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
