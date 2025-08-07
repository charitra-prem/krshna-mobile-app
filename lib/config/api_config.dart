class ApiConfig {
  // OpenRouter API Configuration
  static const String openRouterApiKey = String.fromEnvironment(
    'OPENROUTER_API_KEY',
    defaultValue: 'YOUR_OPENROUTER_API_KEY_HERE', // Replace with your actual API key
  );
  
  static const String openRouterApiUrl = 'https://openrouter.ai/api/v1/chat/completions';
  static const String llmModel = 'deepseek/deepseek-chat'; // Horizon Beta equivalent
  
  // Alternative models you can use:
  // static const String llmModel = 'anthropic/claude-3.5-sonnet';
  // static const String llmModel = 'openai/gpt-4-turbo';
  // static const String llmModel = 'meta-llama/llama-3.1-405b-instruct';
  
  // App Configuration
  static const String appName = 'Krishna Voice Assistant';
  static const String appUrl = 'https://github.com/your-username/krshna_mobile_app';
  
  // Validate configuration
  static bool get isConfigured {
    return openRouterApiKey != 'YOUR_OPENROUTER_API_KEY_HERE' && 
           openRouterApiKey.isNotEmpty;
  }
}
