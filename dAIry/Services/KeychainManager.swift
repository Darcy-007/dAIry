import Foundation
import Security

/// Manager for secure storage of sensitive data using iOS Keychain
class KeychainManager {
    
    // MARK: - Singleton
    
    static let shared = KeychainManager()
    private init() {}
    
    // MARK: - Constants
    
    private struct Constants {
        static let service = "com.dairy.app"
        static let claudeAPIKeyAccount = "claude_api_key"
        static let geminiAPIKeyAccount = "gemini_api_key"
    }
    
    // MARK: - Public Methods
    
    /// Stores the Claude API key securely in the keychain
    /// - Parameter apiKey: The API key to store
    /// - Throws: KeychainError if the operation fails
    func storeClaudeAPIKey(_ apiKey: String) throws {
        try storeString(apiKey, account: Constants.claudeAPIKeyAccount)
    }
    
    /// Retrieves the Claude API key from the keychain
    /// - Returns: The stored API key
    /// - Throws: KeychainError if the key is not found or cannot be retrieved
    func getClaudeAPIKey() throws -> String {
        return try getString(account: Constants.claudeAPIKeyAccount)
    }
    
    /// Removes the Claude API key from the keychain
    /// - Throws: KeychainError if the operation fails
    func removeClaudeAPIKey() throws {
        try deleteItem(account: Constants.claudeAPIKeyAccount)
    }
    
    /// Checks if a Claude API key exists in the keychain
    /// - Returns: True if the key exists, false otherwise
    func hasClaudeAPIKey() -> Bool {
        do {
            _ = try getClaudeAPIKey()
            return true
        } catch {
            return false
        }
    }
    
    // MARK: - Gemini API Key Methods
    
    /// Stores the Gemini API key securely in the keychain
    /// - Parameter apiKey: The API key to store
    /// - Throws: KeychainError if the operation fails
    func storeGeminiAPIKey(_ apiKey: String) throws {
        try storeString(apiKey, account: Constants.geminiAPIKeyAccount)
    }
    
    /// Retrieves the Gemini API key from the keychain
    /// - Returns: The stored API key
    /// - Throws: KeychainError if the key is not found or cannot be retrieved
    func getGeminiAPIKey() throws -> String {
        return try getString(account: Constants.geminiAPIKeyAccount)
    }
    
    /// Removes the Gemini API key from the keychain
    /// - Throws: KeychainError if the operation fails
    func removeGeminiAPIKey() throws {
        try deleteItem(account: Constants.geminiAPIKeyAccount)
    }
    
    /// Checks if a Gemini API key exists in the keychain
    /// - Returns: True if the key exists, false otherwise
    func hasGeminiAPIKey() -> Bool {
        do {
            _ = try getGeminiAPIKey()
            return true
        } catch {
            return false
        }
    }
    
    // MARK: - Private Methods
    
    /// Stores a string value in the keychain
    /// - Parameters:
    ///   - value: The string value to store
    ///   - account: The account identifier for the keychain item
    /// - Throws: KeychainError if the operation fails
    private func storeString(_ value: String, account: String) throws {
        guard let data = value.data(using: .utf8) else {
            throw KeychainError.invalidData
        }
        
        // First, try to update existing item
        let updateQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Constants.service,
            kSecAttrAccount as String: account
        ]
        
        let updateAttributes: [String: Any] = [
            kSecValueData as String: data
        ]
        
        let updateStatus = SecItemUpdate(updateQuery as CFDictionary, updateAttributes as CFDictionary)
        
        if updateStatus == errSecSuccess {
            return // Successfully updated existing item
        }
        
        // If update failed because item doesn't exist, add new item
        if updateStatus == errSecItemNotFound {
            let addQuery: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: Constants.service,
                kSecAttrAccount as String: account,
                kSecValueData as String: data,
                kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            ]
            
            let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
            
            if addStatus != errSecSuccess {
                throw KeychainError.operationFailed(addStatus)
            }
        } else {
            throw KeychainError.operationFailed(updateStatus)
        }
    }
    
    /// Retrieves a string value from the keychain
    /// - Parameter account: The account identifier for the keychain item
    /// - Returns: The stored string value
    /// - Throws: KeychainError if the item is not found or cannot be retrieved
    private func getString(account: String) throws -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Constants.service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        
        guard status == errSecSuccess else {
            if status == errSecItemNotFound {
                throw KeychainError.itemNotFound
            } else {
                throw KeychainError.operationFailed(status)
            }
        }
        
        guard let data = result as? Data,
              let string = String(data: data, encoding: .utf8) else {
            throw KeychainError.invalidData
        }
        
        return string
    }
    
    /// Deletes an item from the keychain
    /// - Parameter account: The account identifier for the keychain item
    /// - Throws: KeychainError if the operation fails
    private func deleteItem(account: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Constants.service,
            kSecAttrAccount as String: account
        ]
        
        let status = SecItemDelete(query as CFDictionary)
        
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.operationFailed(status)
        }
    }
}

// MARK: - Keychain Error

/// Errors that can occur during keychain operations
enum KeychainError: Error, LocalizedError {
    case itemNotFound
    case invalidData
    case operationFailed(OSStatus)
    
    var errorDescription: String? {
        switch self {
        case .itemNotFound:
            return "The requested item was not found in the keychain"
        case .invalidData:
            return "The data could not be processed"
        case .operationFailed(let status):
            return "Keychain operation failed with status: \(status)"
        }
    }
    
    var recoverySuggestion: String? {
        switch self {
        case .itemNotFound:
            return "Please ensure the item has been stored in the keychain"
        case .invalidData:
            return "Please check that the data is in the correct format"
        case .operationFailed:
            return "Please try the operation again or restart the app"
        }
    }
}