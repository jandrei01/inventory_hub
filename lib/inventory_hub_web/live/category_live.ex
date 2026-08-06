defmodule InventoryHubWeb.CategoryLive do
  use InventoryHubWeb, :live_view

  alias InventoryHub.Inventory
  alias InventoryHub.Inventory.Category

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Categories")
     |> assign(:search, "")
     |> assign(:categories, Inventory.list_categories())
     |> assign(:form, nil)
     |> assign(:editing, nil)}
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("search", %{"search" => search}, socket) do
    categories = Inventory.list_categories(search: search)
    {:noreply, assign(socket, search: search, categories: categories)}
  end

  def handle_event("new", _, socket) do
    changeset = Inventory.change_category(%Category{})
    {:noreply, assign(socket, form: to_form(changeset), editing: :new)}
  end

  def handle_event("edit", %{"id" => id}, socket) do
    category = Inventory.get_category!(id)
    changeset = Inventory.change_category(category)
    {:noreply, assign(socket, form: to_form(changeset), editing: category)}
  end

  def handle_event("cancel", _, socket) do
    {:noreply, assign(socket, form: nil, editing: nil)}
  end

  def handle_event("validate", %{"category" => params}, socket) do
    category = if socket.assigns.editing == :new, do: %Category{}, else: socket.assigns.editing

    changeset =
      Inventory.change_category(category, params)
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, form: to_form(changeset))}
  end

  def handle_event("save", %{"category" => params}, socket) do
    case socket.assigns.editing do
      :new -> save_category(socket, :new, params)
      category -> save_category(socket, :edit, category, params)
    end
  end

  def handle_event("delete", %{"id" => id}, socket) do
    if socket.assigns.current_scope.user.role != "super_admin" do
      {:noreply, put_flash(socket, :error, "Only Super Admin can delete categories.")}
    else
      category = Inventory.get_category!(id)

      case Inventory.delete_category(category) do
        {:ok, _} ->
          {:noreply,
           socket
           |> put_flash(:info, "Category deleted.")
           |> assign(:categories, Inventory.list_categories(search: socket.assigns.search))}

        {:error, _} ->
          {:noreply, put_flash(socket, :error, "Cannot delete category with associated products.")}
      end
    end
  end

  defp save_category(socket, :new, params) do
    case Inventory.create_category(params) do
      {:ok, _} ->
        {:noreply,
         socket
         |> put_flash(:info, "Category created.")
         |> assign(:categories, Inventory.list_categories(search: socket.assigns.search))
         |> assign(:form, nil)
         |> assign(:editing, nil)}

      {:error, changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  defp save_category(socket, :edit, category, params) do
    case Inventory.update_category(category, params) do
      {:ok, _} ->
        {:noreply,
         socket
         |> put_flash(:info, "Category updated.")
         |> assign(:categories, Inventory.list_categories(search: socket.assigns.search))
         |> assign(:form, nil)
         |> assign(:editing, nil)}

      {:error, changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="space-y-6">
        <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
          <h1 class="text-3xl font-bold">Categories</h1>
          <button class="btn btn-primary" phx-click="new">
            <.icon name="hero-plus" class="size-5" /> Add Category
          </button>
        </div>

        <!-- Search -->
        <form phx-change="search" class="form-control">
          <input
            type="text"
            name="search"
            value={@search}
            placeholder="Search categories..."
            class="input input-bordered w-full max-w-md"
            phx-debounce="300"
          />
        </form>

        <!-- Modal -->
        <.modal :if={@form} id="category-modal" show on_cancel={JS.push("cancel")}>
          <h3 class="text-lg font-bold mb-4">
            {if @editing == :new, do: "New Category", else: "Edit Category"}
          </h3>
          <.form for={@form} phx-change="validate" phx-submit="save" class="space-y-4">
            <.input field={@form[:name]} label="Name" required />
            <.input field={@form[:description]} label="Description" type="textarea" />
            <div class="flex justify-end gap-2 mt-6">
              <button type="button" class="btn btn-ghost" phx-click="cancel">Cancel</button>
              <button type="submit" class="btn btn-primary" phx-disable-with="Saving...">
                Save
              </button>
            </div>
          </.form>
        </.modal>

        <!-- Table -->
        <div class="overflow-x-auto">
          <table class="table">
            <thead>
              <tr>
                <th>Name</th>
                <th>Description</th>
                <th>Created</th>
                <th>Actions</th>
              </tr>
            </thead>
            <tbody>
              <tr :if={Enum.empty?(@categories)}>
                <td colspan="4" class="text-center text-base-content/60 py-8">
                  No categories found. Click "Add Category" to create one.
                </td>
              </tr>
              <tr :for={category <- @categories} class="hover">
                <td class="font-medium">{category.name}</td>
                <td class="max-w-xs truncate">{category.description}</td>
                <td>{Calendar.strftime(category.inserted_at, "%b %d, %Y")}</td>
                <td>
                  <div class="flex gap-1">
                    <button class="btn btn-ghost btn-sm" phx-click="edit" phx-value-id={category.id}>
                      <.icon name="hero-pencil-square-micro" class="size-4" />
                    </button>
                    <button
                      :if={@current_scope.user.role == "super_admin"}
                      class="btn btn-ghost btn-sm text-error"
                      phx-click="delete"
                      phx-value-id={category.id}
                      data-confirm="Are you sure you want to delete this category?"
                    >
                      <.icon name="hero-trash-micro" class="size-4" />
                    </button>
                  </div>
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
