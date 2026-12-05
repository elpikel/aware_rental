defmodule AwareRental.Jobs do
  @moduledoc false

  def insert_each(jobs) when is_list(jobs) do
    jobs
    |> Enum.reduce_while({:ok, []}, fn job, {:ok, inserted} ->
      case Oban.insert(job) do
        {:ok, inserted_job} -> {:cont, {:ok, [inserted_job | inserted]}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
    |> case do
      {:ok, inserted} -> {:ok, Enum.reverse(inserted)}
      {:error, reason} -> {:error, reason}
    end
  end
end
