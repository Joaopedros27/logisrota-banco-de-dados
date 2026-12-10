DROP DATABASE IF EXISTS logisrota;
CREATE DATABASE logisrota;
USE logisrota;

-- 2. Superentidade Cliente (com Endereço composto)
CREATE TABLE cliente (
    id_cliente INT AUTO_INCREMENT PRIMARY KEY,
    nome VARCHAR(100) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    logradouro VARCHAR(100) NOT NULL,
    numero VARCHAR(15) NOT NULL,
    bairro VARCHAR(60) NOT NULL,
    cidade VARCHAR(60) NOT NULL,
    estado CHAR(2) NOT NULL,
    cep CHAR(8) NOT NULL,
    tipo_cliente ENUM('PF', 'PJ') NOT NULL
);

-- 3. Especializações de Cliente (Herança Disjunta e Total)
CREATE TABLE pessoa_fisica (
    id_cliente INT PRIMARY KEY,
    cpf CHAR(11) UNIQUE NOT NULL
);

CREATE TABLE pessoa_juridica (
    id_cliente INT PRIMARY KEY,
    cnpj CHAR(14) UNIQUE NOT NULL,
    razao_social VARCHAR(120) NOT NULL
);

-- 4. Telefone multivalorado de Cliente
CREATE TABLE telefone_cliente (
    id_telefone INT AUTO_INCREMENT PRIMARY KEY,
    id_cliente INT NOT NULL,
    numero_telefone VARCHAR(20) NOT NULL
);

-- 5. Motorista
CREATE TABLE motorista (
    cnh VARCHAR(11) PRIMARY KEY,
    nome VARCHAR(100) NOT NULL,
    categoria_cnh VARCHAR(5) NOT NULL,
    data_validade_cnh DATE NOT NULL
);

-- 6. Telefone multivalorado de Motorista
CREATE TABLE telefone_motorista (
    id_telefone INT AUTO_INCREMENT PRIMARY KEY,
    cnh_motorista VARCHAR(11) NOT NULL,
    numero_telefone VARCHAR(20) NOT NULL
);

-- 7. Veículo
CREATE TABLE veiculo (
    placa CHAR(7) PRIMARY KEY,
    modelo VARCHAR(60) NOT NULL,
    marca VARCHAR(50) NOT NULL,
    ano INT NOT NULL,
    capacidade_carga_kg DECIMAL(10,2) NOT NULL,
    status_veiculo ENUM('Disponivel', 'Em Rota', 'Manutencao') NOT NULL
);

-- 8. Rota (CNH e Placa aceitam NULL para rotas pendentes)
CREATE TABLE rota (
    id_rota INT AUTO_INCREMENT PRIMARY KEY,
    origem VARCHAR(100) NOT NULL,
    destino VARCHAR(100) NOT NULL,
    data_saida DATETIME NULL,
    data_chegada_prevista DATETIME NULL,
    status_rota ENUM('Pendente', 'Em Andamento', 'Concluida', 'Cancelada') NOT NULL,
    id_cliente INT NOT NULL,
    cnh_motorista VARCHAR(11) NULL,
    placa_veiculo CHAR(7) NULL
);

-- 9. Manutenção
CREATE TABLE manutencao (
    id_manutencao INT AUTO_INCREMENT PRIMARY KEY,
    placa_veiculo CHAR(7) NOT NULL,
    data_manutencao DATE NOT NULL,
    descricao TEXT NOT NULL,
    custo_mao_de_obra DECIMAL(10,2) NOT NULL
);

-- 10. Peça
CREATE TABLE peca (
    id_peca INT AUTO_INCREMENT PRIMARY KEY,
    nome_peca VARCHAR(100) NOT NULL,
    fabricante VARCHAR(60) NOT NULL,
    valor_unitario DECIMAL(10,2) NOT NULL
);

-- 11. Tabela associativa N:M (Manutenção <-> Peça)
CREATE TABLE manutencao_peca (
    id_manutencao INT NOT NULL,
    id_peca INT NOT NULL,
    quantidade INT NOT NULL,
    PRIMARY KEY (id_manutencao, id_peca)
);

-- ==========================================================
-- CHAVES ESTRANGEIRAS (Declaradas após a criação das tabelas)
-- ==========================================================

ALTER TABLE pessoa_fisica
    ADD CONSTRAINT fk_pf_cliente FOREIGN KEY (id_cliente) REFERENCES cliente(id_cliente);

ALTER TABLE pessoa_juridica
    ADD CONSTRAINT fk_pj_cliente FOREIGN KEY (id_cliente) REFERENCES cliente(id_cliente);

ALTER TABLE telefone_cliente
    ADD CONSTRAINT fk_tel_cliente FOREIGN KEY (id_cliente) REFERENCES cliente(id_cliente);

ALTER TABLE telefone_motorista
    ADD CONSTRAINT fk_tel_motorista FOREIGN KEY (cnh_motorista) REFERENCES motorista(cnh);

ALTER TABLE rota
    ADD CONSTRAINT fk_rota_cliente FOREIGN KEY (id_cliente) REFERENCES cliente(id_cliente),
    ADD CONSTRAINT fk_rota_motorista FOREIGN KEY (cnh_motorista) REFERENCES motorista(cnh),
    ADD CONSTRAINT fk_rota_veiculo FOREIGN KEY (placa_veiculo) REFERENCES veiculo(placa);

ALTER TABLE manutencao
    ADD CONSTRAINT fk_manutencao_veiculo FOREIGN KEY (placa_veiculo) REFERENCES veiculo(placa);

ALTER TABLE manutencao_peca
    ADD CONSTRAINT fk_mp_manutencao FOREIGN KEY (id_manutencao) REFERENCES manutencao(id_manutencao),
    ADD CONSTRAINT fk_mp_peca FOREIGN KEY (id_peca) REFERENCES peca(id_peca);
