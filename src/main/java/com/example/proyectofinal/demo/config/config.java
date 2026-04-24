package com.example.proyectofinal.demo.config;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.ai.azure.openai.AzureOpenAiEmbeddingModel;
import org.springframework.ai.azure.openai.AzureOpenAiEmbeddingOptions;
import org.springframework.ai.document.MetadataMode;
import org.springframework.ai.embedding.EmbeddingModel;
import org.springframework.beans.factory.annotation.Value;

import com.azure.ai.openai.OpenAIClient;
import com.azure.ai.openai.OpenAIClientBuilder;
import com.azure.core.credential.AzureKeyCredential;
import org.springframework.ai.chat.client.ChatClient;

@Configuration
public class config {

    @Value("${spring.ai.azure.openai.endpoint}")
    private String endpoint;

    @Value("${spring.ai.azure.openai.api-key}")
    private String apiKey;

    @Value("${spring.ai.azure.openai.embedding.options.deployment-name}")
    private String deploymentName;

    @Bean
    public EmbeddingModel embeddingModel() {
        OpenAIClient client = new OpenAIClientBuilder()
        .credential(new AzureKeyCredential(apiKey))
        .endpoint(endpoint)
        .buildClient();

        AzureOpenAiEmbeddingOptions options = new AzureOpenAiEmbeddingOptions();
        options.setDeploymentName(deploymentName);
        options.setDimensions(768);

        return new AzureOpenAiEmbeddingModel(
            client,
            MetadataMode.NONE,
            options
        );
    }

}
