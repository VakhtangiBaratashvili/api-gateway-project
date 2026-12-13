package ge.tsu.inventory.inventory_service.dto;

import jakarta.validation.constraints.Min;

public record UpdateStockRequest(@Min(0) int quantity) {
}
