package ge.tsu.inventory.inventory_service.config;

import ge.tsu.inventory.inventory_service.entity.InventoryItem;
import ge.tsu.inventory.inventory_service.repository.InventoryItemRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.CommandLineRunner;
import org.springframework.stereotype.Component;

import java.util.List;

/** Seeds demo stock into the in-memory database on startup. */
@Component
@RequiredArgsConstructor
public class DataInitializer implements CommandLineRunner {

    private final InventoryItemRepository inventoryItemRepository;

    @Override
    public void run(String... args) {
        if (inventoryItemRepository.count() == 0) {
            inventoryItemRepository.saveAll(List.of(
                    new InventoryItem("SKU-1001", "Keyboard", 25),
                    new InventoryItem("SKU-1002", "Mouse", 40),
                    new InventoryItem("SKU-1003", "Monitor", 7)));
        }
    }
}
