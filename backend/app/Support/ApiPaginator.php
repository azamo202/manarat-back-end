<?php

namespace App\Support;

use Illuminate\Contracts\Pagination\LengthAwarePaginator;

final class ApiPaginator
{
    /**
     * One consistent pagination envelope for every list endpoint.
     *
     * @param  callable(mixed): mixed|null  $map
     */
    public static function envelope(LengthAwarePaginator $paginator, ?callable $map = null): array
    {
        $items = collect($paginator->items());

        return [
            'data' => ($map ? $items->map($map) : $items)->values()->all(),
            'meta' => [
                'current_page' => $paginator->currentPage(),
                'last_page' => $paginator->lastPage(),
                'per_page' => $paginator->perPage(),
                'total' => $paginator->total(),
            ],
        ];
    }
}
