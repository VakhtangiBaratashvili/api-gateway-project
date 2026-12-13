package ge.tsu.inventory.inventory_service.service;

import ge.tsu.inventory.inventory_service.dto.InventoryItemResponse;
import ge.tsu.inventory.inventory_service.dto.UpdateStockRequest;
import ge.tsu.inventory.inventory_service.entity.InventoryItem;
import ge.tsu.inventory.inventory_service.exception.InventoryItemNotFoundException;
import ge.tsu.inventory.inventory_service.repository.InventoryItemRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class InventoryServiceImplTest {

    @Mock
    private InventoryItemRepository inventoryItemRepository;

    @InjectMocks
    private InventoryServiceImpl inventoryService;

    @Test
    void updateStockChangesQuantity() {
        InventoryItem item = new InventoryItem("SKU-1", "Keyboard", 5);
        when(inventoryItemRepository.findById("SKU-1")).thenReturn(Optional.of(item));
        when(inventoryItemRepository.saveAndFlush(any(InventoryItem.class))).thenAnswer(inv -> inv.getArgument(0));

        InventoryItemResponse response = inventoryService.updateStock("SKU-1", new UpdateStockRequest(12));

        assertThat(response.sku()).isEqualTo("SKU-1");
        assertThat(response.quantity()).isEqualTo(12);
    }

    @Test
    void findBySkuThrowsWhenMissing() {
        when(inventoryItemRepository.findById("NOPE")).thenReturn(Optional.empty());

        assertThatThrownBy(() -> inventoryService.findBySku("NOPE"))
                .isInstanceOf(InventoryItemNotFoundException.class)
                .hasMessageContaining("NOPE");
    }
}
