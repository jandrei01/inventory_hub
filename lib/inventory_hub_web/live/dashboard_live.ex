defmodule InventoryHubWeb.DashboardLive do
  use InventoryHubWeb, :live_view

  alias InventoryHub.Inventory

  @impl true
  def mount(_params, _session, socket) do
    stats = Inventory.dashboard_stats()
    low_stock = Inventory.low_stock_products()
    recent_movements = Inventory.list_stock_movements() |> Enum.take(10)

    {:ok,
     socket
     |> assign(:page_title, "Dashboard")
     |> assign(:stats, stats)
     |> assign(:low_stock, low_stock)
     |> assign(:recent_movements, recent_movements)}
  end

  defp stock_ratio(product) do
    if product.reorder_level > 0,
      do: product.quantity / product.reorder_level,
      else: 1.0
  end

  defp stock_bar_color(product) do
    ratio = stock_ratio(product)

    cond do
      ratio < 0.5 -> "bg-error"
      ratio < 0.8 -> "bg-warning"
      true -> "bg-success"
    end
  end

  defp stock_bar_width(product) do
    pct = min(stock_ratio(product) * 100, 100) |> round()
    "width: #{pct}%"
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="space-y-6">
        <h1 class="text-3xl font-bold">Dashboard</h1>

        <!-- Stat Cards -->
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
          <.stat_card
            label="Total Products"
            value={@stats.total_products}
            icon="hero-cube"
            border_color="border-l-base-content/30"
          />
          <.stat_card
            label="Categories"
            value={@stats.total_categories}
            icon="hero-tag"
            border_color="border-l-base-content/30"
          />
          <.stat_card
            label="Suppliers"
            value={@stats.total_suppliers}
            icon="hero-truck"
            border_color="border-l-base-content/30"
          />

          <!-- Low Stock — danger fill when count > 0 -->
          <div class={[
            "relative rounded-xl border-l-3 p-5 flex items-center justify-between",
            @stats.low_stock_count > 0 && "bg-error/15 border-l-error",
            @stats.low_stock_count == 0 && "bg-base-200 border-l-success"
          ]}>
            <div>
              <p class="text-xs font-medium uppercase tracking-wide text-base-content/60">Low Stock</p>
              <p class={[
                "text-3xl font-extrabold mt-1",
                @stats.low_stock_count > 0 && "text-error",
                @stats.low_stock_count == 0 && "text-success"
              ]}>
                {@stats.low_stock_count}
              </p>
            </div>
            <div class="flex flex-col items-end gap-2">
              <.icon name="hero-exclamation-triangle" class={[
                "size-7",
                @stats.low_stock_count > 0 && "text-error",
                @stats.low_stock_count == 0 && "text-success/50"
              ]} />
              <span
                :if={@stats.low_stock_count > 0}
                class="text-[10px] font-semibold uppercase tracking-wider bg-error text-error-content px-2 py-0.5 rounded-full"
              >
                needs action
              </span>
            </div>
          </div>
        </div>

        <!-- Inventory Value -->
        <div class="bg-base-200 rounded-xl border-l-3 border-l-base-content/30 p-5">
          <p class="text-xs font-medium uppercase tracking-wide text-base-content/60">
            Total Inventory Value
          </p>
          <div class="flex items-center gap-3 mt-1">
            <p class="text-3xl font-extrabold">
              ₱{Decimal.round(@stats.total_value, 2) |> Decimal.to_string(:normal)}
            </p>
            <span class="inline-flex items-center gap-1 text-xs font-semibold bg-success/20 text-success px-2.5 py-1 rounded-full">
              <.icon name="hero-arrow-trending-up-micro" class="size-3.5" />
              healthy
            </span>
          </div>
        </div>

        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <!-- Low Stock Alert -->
          <div class="bg-base-200 rounded-xl p-5">
            <div class="flex items-center justify-between mb-4">
              <h2 class="text-base font-semibold flex items-center gap-2">
                <.icon name="hero-exclamation-triangle" class="size-5 text-error" />
                Low Stock Alert
              </h2>
              <span :if={!Enum.empty?(@low_stock)} class="text-xs text-base-content/50">
                {length(@low_stock)} items
              </span>
            </div>

            <%= if Enum.empty?(@low_stock) do %>
              <div class="flex items-center gap-3 py-6 text-base-content/50">
                <.icon name="hero-check-circle" class="size-6 text-success" />
                <p>All products are well stocked.</p>
              </div>
            <% else %>
              <div class="space-y-3">
                <div
                  :for={product <- @low_stock}
                  class="flex items-center gap-4 bg-base-300/50 rounded-lg px-4 py-3"
                >
                  <div class="flex-1 min-w-0">
                    <.link navigate={~p"/products"} class="text-sm font-medium hover:text-primary transition-colors">
                      {product.name}
                    </.link>
                    <div class="flex items-center gap-2 mt-1.5">
                      <!-- Progress bar -->
                      <div class="flex-1 h-1.5 bg-base-300 rounded-full overflow-hidden">
                        <div
                          class={["h-full rounded-full", stock_bar_color(product)]}
                          style={stock_bar_width(product)}
                        />
                      </div>
                      <span class="text-xs text-base-content/60 whitespace-nowrap tabular-nums">
                        {product.quantity} of {product.reorder_level}
                      </span>
                    </div>
                  </div>
                </div>
              </div>
            <% end %>
          </div>

          <!-- Recent Activity -->
          <div class="bg-base-200 rounded-xl p-5">
            <div class="flex items-center justify-between mb-4">
              <h2 class="text-base font-semibold flex items-center gap-2">
                <.icon name="hero-clock" class="size-5 text-base-content/50" />
                Recent Activity
              </h2>
            </div>

            <%= if Enum.empty?(@recent_movements) do %>
              <div class="flex items-center gap-3 py-6 text-base-content/50">
                <.icon name="hero-inbox" class="size-6" />
                <p>No stock movements yet.</p>
              </div>
            <% else %>
              <div class="space-y-2">
                <div
                  :for={movement <- @recent_movements}
                  class="flex items-center gap-3 bg-base-300/50 rounded-lg px-4 py-2.5"
                >
                  <div class={[
                    "size-7 rounded-full flex items-center justify-center shrink-0",
                    movement.type == "in" && "bg-success/20",
                    movement.type == "out" && "bg-warning/20"
                  ]}>
                    <.icon
                      name={if movement.type == "in", do: "hero-arrow-down-micro", else: "hero-arrow-up-micro"}
                      class={[
                        "size-4",
                        movement.type == "in" && "text-success",
                        movement.type == "out" && "text-warning"
                      ]}
                    />
                  </div>
                  <div class="flex-1 min-w-0">
                    <p class="text-sm font-medium truncate">{movement.product.name}</p>
                    <p class="text-xs text-base-content/50">
                      {Calendar.strftime(movement.inserted_at, "%b %d, %H:%M")}
                    </p>
                  </div>
                  <span class={[
                    "text-sm font-semibold tabular-nums",
                    movement.type == "in" && "text-success",
                    movement.type == "out" && "text-warning"
                  ]}>
                    {if movement.type == "in", do: "+", else: "-"}{movement.quantity}
                  </span>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end

  attr :label, :string, required: true
  attr :value, :any, required: true
  attr :icon, :string, required: true
  attr :border_color, :string, default: "border-l-base-content/30"

  defp stat_card(assigns) do
    ~H"""
    <div class={["bg-base-200 rounded-xl border-l-3 p-5 flex items-center justify-between", @border_color]}>
      <div>
        <p class="text-xs font-medium uppercase tracking-wide text-base-content/60">{@label}</p>
        <p class="text-3xl font-extrabold mt-1">{@value}</p>
      </div>
      <.icon name={@icon} class="size-7 text-base-content/20" />
    </div>
    """
  end
end
