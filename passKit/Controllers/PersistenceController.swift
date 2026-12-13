//
//  PersistenceController.swift
//  passKit
//
//  Created by Mingshen Sun on 12/28/24.
//  Copyright © 2024 Bob Sun. All rights reserved.
//

import CoreData

public class PersistenceController {
    public static let shared = PersistenceController()
    static let modelName = "pass"

    public func viewContext() -> NSManagedObjectContext {
        container.viewContext
    }

    let container: NSPersistentContainer
    let repositoryURL: URL

    init(storeURL: URL = Globals.dbURL, repositoryURL: URL = Globals.repositoryURL) {
        self.container = NSPersistentContainer(name: Self.modelName, managedObjectModel: .sharedModel)
        self.repositoryURL = repositoryURL
        let description = container.persistentStoreDescriptions.first
        description?.shouldMigrateStoreAutomatically = false
        description?.shouldInferMappingModelAutomatically = false
        description?.url = storeURL
        setup()
    }

    func setup() {
        container.loadPersistentStores { _, error in
            if error != nil {
                self.reinitializePersistentStore()
            }
        }
    }

    func reinitializePersistentStore() {
        deletePersistentStore()
        container.loadPersistentStores { _, finalError in
            if let finalError {
                fatalError("Failed to load persistent stores: \(finalError.localizedDescription)")
            }
        }
        PasswordEntity.initPasswordEntityCoreData(url: repositoryURL, in: container.viewContext)
        try? container.viewContext.save()
    }

    func deletePersistentStore(inMemoryStore: Bool = false) {
        let coordinator = container.persistentStoreCoordinator

        guard let storeURL = container.persistentStoreDescriptions.first?.url else {
            return
        }
        do {
            if #available(iOS 15.0, *) {
                let storeType: NSPersistentStore.StoreType = inMemoryStore ? .inMemory : .sqlite
                try coordinator.destroyPersistentStore(at: storeURL, type: storeType)
            } else {
                let storeType: String = inMemoryStore ? NSInMemoryStoreType : NSSQLiteStoreType
                try coordinator.destroyPersistentStore(at: storeURL, ofType: storeType)
            }
        } catch {
            fatalError("Failed to destroy persistent store: \(error)")
        }
    }

    public func save() {
        let context = viewContext()

        if context.hasChanges {
            do {
                try context.save()
            } catch {
                fatalError("Failed to save changes: \(error)")
            }
        }
    }
}

extension NSManagedObjectModel {
    #if SWIFT_PACKAGE
        // momc is unavailable outside Xcode, so the model of pass.xcdatamodeld is built by hand.
        // scripts/check_core_data_model.py compares this against the xcdatamodel XML.
        static let sharedModel: NSManagedObjectModel = {
            let entity = NSEntityDescription()
            entity.name = "PasswordEntity"
            entity.managedObjectClassName = "passKit.PasswordEntity"

            func attribute(_ name: String, _ type: NSAttributeType, optional: Bool, defaultValue: Any? = nil) -> NSAttributeDescription {
                let description = NSAttributeDescription()
                description.name = name
                description.attributeType = type
                description.isOptional = optional
                description.defaultValue = defaultValue
                return description
            }

            let image = attribute("image", .binaryDataAttributeType, optional: true)
            image.allowsExternalBinaryDataStorage = true

            let children = NSRelationshipDescription()
            children.name = "children"
            children.destinationEntity = entity
            children.isOptional = true
            children.minCount = 0
            children.maxCount = 0
            children.deleteRule = .nullifyDeleteRule

            let parent = NSRelationshipDescription()
            parent.name = "parent"
            parent.destinationEntity = entity
            parent.isOptional = true
            parent.minCount = 0
            parent.maxCount = 1
            parent.deleteRule = .nullifyDeleteRule

            children.inverseRelationship = parent
            parent.inverseRelationship = children

            entity.properties = [
                image,
                attribute("isDir", .booleanAttributeType, optional: false, defaultValue: false),
                attribute("isSynced", .booleanAttributeType, optional: false, defaultValue: true),
                attribute("name", .stringAttributeType, optional: false),
                attribute("path", .stringAttributeType, optional: false),
                children,
                parent,
            ]

            let model = NSManagedObjectModel()
            model.entities = [entity]
            return model
        }()
    #else
        static let sharedModel: NSManagedObjectModel = {
            let url = Bundle(identifier: Globals.passKitBundleIdentifier)!.url(forResource: "pass", withExtension: "momd")!
            guard let managedObjectModel = NSManagedObjectModel(contentsOf: url) else {
                fatalError("Failed to create managed object model: \(url)")
            }
            return managedObjectModel
        }()
    #endif
}
